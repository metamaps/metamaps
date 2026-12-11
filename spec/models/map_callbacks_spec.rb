# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Map, type: :model do
  let(:user) { create(:user) }
  let(:editor) { create(:user) }
  let!(:broadcasts) { capture_broadcasts }

  describe 'creating a map' do
    it 'makes the creator follow it when follow_map_on_created is "1"' do
      user.settings.follow_map_on_created = '1'
      user.save!
      map = create(:map, user: user)
      expect(Follow.find_by(followed: map, user: user).follow_reason.created).to be true
    end

    it "makes the creator follow it with a new user's default settings" do
      pending 'UserPreference defaults are booleans, but FollowService compares them to "1" (issue draft 13)'
      map = create(:map, user: user)
      expect(Follow.find_by(followed: map, user: user)).to be_present
    end
  end

  describe 'editing a map' do
    let(:map) { create(:map, user: user, name: 'Old name') }

    before { broadcasts.clear }

    it 'broadcasts mapUpdated when the name changes' do
      map.update!(name: 'New name', updated_by: editor)
      expect(broadcasts).to include(["map_#{map.id}", { type: 'mapUpdated' }])
    end

    it 'does not broadcast when nothing watched changed' do
      map.update!(updated_by: editor)
      expect(broadcasts).to be_empty
    end

    it 'makes the editor follow the map, if their settings say so' do
      pending 'Map#after_updated_async is defined but never registered as a callback (issue draft 13)'
      editor.settings.follow_map_on_contributed = '1'
      editor.save!
      map.update!(name: 'New name', updated_by: editor)
      run_jobs
      expect(Follow.find_by(followed: map, user: editor)).to be_present
    end
  end

  describe 'changing permission' do
    let(:map) { create(:map, user: user, permission: 'commons') }

    it 'updates the permission of topics and synapses that defer to it' do
      topic = create(:topic, user: user, defer_to_map: map)
      synapse = create(:synapse, user: user, defer_to_map: map)
      map.update!(permission: 'private')
      expect(topic.reload.permission).to eq 'private'
      expect(synapse.reload.permission).to eq 'private'
    end

    it 'leaves topics that do not defer to it alone' do
      topic = create(:topic, user: user, permission: 'commons')
      map.update!(permission: 'private')
      expect(topic.reload.permission).to eq 'commons'
    end
  end

  describe 'deleting a map' do
    it 'detaches maps that were forked from it' do
      map = create(:map, user: user)
      fork = create(:map, user: user, source_id: map.id)
      map.destroy
      expect(fork.reload.source_id).to be_nil
    end
  end
end
