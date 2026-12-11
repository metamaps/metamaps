# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Topic, type: :model do
  let(:user) { create(:user) }
  let(:editor) { create(:user) }
  let!(:broadcasts) { capture_broadcasts }

  describe 'editing a topic' do
    let(:topic) { create(:topic, user: user, name: 'Old name') }
    let!(:maps) { create_list(:map, 2, user: user) }

    before do
      maps.each { |map| create(:mapping, map: map, mappable: topic, user: user) }
      broadcasts.clear
    end

    it 'broadcasts topicUpdated to every map the topic is on' do
      topic.update!(name: 'New name', updated_by: editor)
      streams = broadcasts.select { |_, payload| payload[:type] == 'topicUpdated' }.map(&:first)
      expect(streams).to match_array(maps.map { |map| "map_#{map.id}" })
    end

    it 'logs a topic_updated event keeping the old value and listing what changed' do
      topic.update!(name: 'New name', updated_by: editor)
      event = Event.where(kind: 'topic_updated', eventable: topic).last
      expect(event.user).to eq editor
      expect(event.meta['name']).to eq 'Old name'
      expect(event.meta['changed']).to eq ['name']
    end

    it 'does nothing when no watched attribute changed' do
      topic.update!(updated_by: editor)
      expect(broadcasts).to be_empty
      expect(Event.where(kind: 'topic_updated').count).to eq 0
    end

    it 'makes the editor follow the topic, if their settings say so' do
      pending 'the background job reloads the topic, so changed_attributes is empty and it never follows (issue draft 13)'
      editor.settings.follow_topic_on_contributed = '1'
      editor.save!
      run_jobs
      topic.update!(name: 'New name', updated_by: editor)
      run_jobs
      expect(Follow.find_by(followed: topic, user: editor)).to be_present
    end
  end

  describe 'creating a topic' do
    it 'makes the creator follow it when follow_topic_on_created is "1"' do
      user.settings.follow_topic_on_created = '1'
      user.save!
      topic = create(:topic, user: user)
      run_jobs
      expect(Follow.find_by(followed: topic, user: user).follow_reason.created).to be true
    end

    it 'does not follow with the default settings (follow_topic_on_created is off by default)' do
      topic = create(:topic, user: user)
      run_jobs
      expect(Follow.find_by(followed: topic, user: user)).to be_nil
    end

    it 'takes its permission from the map it defers to' do
      map = create(:map, user: user, permission: 'private')
      topic = create(:topic, user: user, permission: 'commons', defer_to_map: map)
      expect(topic.permission).to eq 'private'
    end
  end

  describe 'creating a "Metamap" topic with no link' do
    let(:metamap) { create(:metacode, name: 'Metamap') }

    it 'creates a new map with the same name and permission, and links to it' do
      expect do
        @topic = create(:topic, user: user, metacode: metamap, name: 'Sub map', permission: 'public', link: '')
      end.to change(Map, :count).by(1)
      map = Map.last
      expect(map).to have_attributes(name: 'Sub map', permission: 'public', user_id: user.id, arranged: true)
      expect(@topic.link).to end_with("/maps/#{map.id}")
    end

    it 'leaves a Metamap topic that already has a link alone' do
      expect { create(:topic, user: user, metacode: metamap, link: 'https://example.com') }.not_to change(Map, :count)
    end
  end
end
