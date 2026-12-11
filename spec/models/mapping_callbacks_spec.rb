# frozen_string_literal: true

require 'rails_helper'

# Mappings put topics and synapses on maps; their callbacks drive realtime updates
# (ActionCable broadcasts on "map_<id>") and the activity log (Events).
RSpec.describe Mapping, type: :model do
  let(:user) { create(:user) }
  let(:map) { create(:map, user: user) }
  let(:topic) { create(:topic, user: user) }
  let!(:broadcasts) { capture_broadcasts }

  def broadcasts_of(type)
    broadcasts.select { |stream, payload| stream == "map_#{map.id}" && payload[:type] == type }.map(&:last)
  end

  describe 'adding a topic to a map' do
    let!(:mapping) { create(:mapping, map: map, mappable: topic, user: user, xloc: 10, yloc: 20) }

    it 'broadcasts topicAdded with the topic and mapping' do
      payload = broadcasts_of('topicAdded').last
      expect(payload).to include(topic: topic.filtered, mapping_id: mapping.id)
    end

    it 'logs a topic_added_to_map event with the position' do
      event = Event.find_by!(kind: 'topic_added_to_map', eventable: topic, map: map)
      expect(event.user).to eq user
      expect(event.meta).to include('x' => 10, 'y' => 20, 'mapping_id' => mapping.id)
    end
  end

  describe 'adding a synapse to a map' do
    let(:synapse) { create(:synapse, user: user) }
    let!(:mapping) { create(:mapping, map: map, mappable: synapse, user: user) }

    it 'broadcasts synapseAdded with the synapse and both topics' do
      payload = broadcasts_of('synapseAdded').last
      expect(payload).to include(synapse: synapse.filtered, topic1: synapse.topic1.filtered,
                                 topic2: synapse.topic2.filtered, mapping_id: mapping.id)
    end

    it 'logs a synapse_added_to_map event' do
      expect(Event.where(kind: 'synapse_added_to_map', eventable: synapse, map: map).count).to eq 1
    end
  end

  describe 'moving a topic' do
    let!(:mapping) { create(:mapping, map: map, mappable: topic, user: user, xloc: 0, yloc: 0) }
    let(:mover) { create(:user) }

    it 'broadcasts topicMoved with the new position' do
      mapping.update!(xloc: 100, yloc: 50, updated_by: mover)
      expect(broadcasts_of('topicMoved').last).to include(id: topic.id, mapping_id: mapping.id, x: 100, y: 50)
    end

    it 'logs a topic_moved_on_map event by the person who moved it' do
      mapping.update!(xloc: 100, yloc: 50, updated_by: mover)
      event = Event.where(kind: 'topic_moved_on_map', eventable: topic, map: map).last
      expect(event.user).to eq mover
      expect(event.meta).to include('x' => 100, 'y' => 50)
    end

    it 'does nothing when the position did not change' do
      mapping.update!(updated_by: mover)
      expect(broadcasts_of('topicMoved')).to be_empty
      expect(Event.where(kind: 'topic_moved_on_map').count).to eq 0
    end
  end

  describe 'removing a topic from a map' do
    let!(:mapping) { create(:mapping, map: map, mappable: topic, user: user, updated_by: user) }

    it 'broadcasts topicRemoved and logs a topic_removed_from_map event' do
      mapping.destroy
      expect(broadcasts_of('topicRemoved').last).to include(id: topic.id, mapping_id: mapping.id)
      expect(Event.where(kind: 'topic_removed_from_map', eventable: topic, map: map).count).to eq 1
    end

    it 'keeps the topic itself' do
      mapping.destroy
      expect(Topic.exists?(topic.id)).to be true
    end

    it "gives a topic that deferred to this map the map's permission, and stops deferring" do
      private_map = create(:map, user: user, permission: 'private')
      deferring = create(:topic, user: user, permission: 'commons', defer_to_map: private_map)
      deferring_mapping = create(:mapping, map: private_map, mappable: deferring, user: user, updated_by: user)
      deferring_mapping.destroy
      deferring.reload
      expect(deferring.permission).to eq 'private'
      expect(deferring.defer_to_map_id).to be_nil
    end
  end

  describe 'removing a synapse from a map' do
    let(:synapse) { create(:synapse, user: user) }
    let!(:mapping) { create(:mapping, map: map, mappable: synapse, user: user, updated_by: user) }

    it 'broadcasts synapseRemoved and logs a synapse_removed_from_map event' do
      mapping.destroy
      expect(broadcasts_of('synapseRemoved').last).to include(id: synapse.id, mapping_id: mapping.id)
      expect(Event.where(kind: 'synapse_removed_from_map', eventable: synapse, map: map).count).to eq 1
    end
  end

  describe 'auto-following the map (background jobs)' do
    let(:contributor) { create(:user) }

    before do
      contributor.settings.follow_map_on_contributed = '1'
      contributor.save!
    end

    it 'makes someone who adds a topic follow the map, if their settings say so' do
      create(:mapping, map: map, mappable: topic, user: contributor)
      run_jobs
      follow = Follow.find_by(followed: map, user: contributor)
      expect(follow).to be_present
      expect(follow.follow_reason.contributed).to be true
    end

    it 'does not follow when the setting is off' do
      contributor.settings.follow_map_on_contributed = '0'
      contributor.save!
      create(:mapping, map: map, mappable: topic, user: contributor)
      run_jobs
      expect(Follow.find_by(followed: map, user: contributor)).to be_nil
    end

    it 'makes someone who moves a topic follow the map, if their settings say so' do
      pending 'the background job reloads the mapping, so xloc_changed? is false and it never follows (issue draft 13)'
      mapping = create(:mapping, map: map, mappable: topic, user: user)
      run_jobs
      mapping.update!(xloc: 500, updated_by: contributor)
      run_jobs
      expect(Follow.find_by(followed: map, user: contributor)).to be_present
    end
  end
end
