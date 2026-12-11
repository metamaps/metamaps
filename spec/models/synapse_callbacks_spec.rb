# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Synapse, type: :model do
  let(:user) { create(:user) }
  let(:editor) { create(:user) }
  let!(:broadcasts) { capture_broadcasts }

  describe 'editing a synapse' do
    let(:synapse) { create(:synapse, user: user, desc: 'old label') }
    let!(:map) { create(:map, user: user) }

    before do
      create(:mapping, map: map, mappable: synapse, user: user)
      broadcasts.clear
    end

    it 'broadcasts synapseUpdated to the maps it is on' do
      synapse.update!(desc: 'new label', updated_by: editor)
      expect(broadcasts).to include(["map_#{map.id}", { type: 'synapseUpdated', id: synapse.id }])
    end

    it 'logs a synapse_updated event keeping the old value' do
      synapse.update!(desc: 'new label', updated_by: editor)
      event = Event.where(kind: 'synapse_updated', eventable: synapse).last
      expect(event.user).to eq editor
      expect(event.meta['desc']).to eq 'old label'
      expect(event.meta['changed']).to eq ['desc']
    end

    it 'does nothing when no watched attribute changed' do
      synapse.update!(updated_by: editor)
      expect(broadcasts).to be_empty
    end
  end

  describe 'creating a synapse' do
    let(:follower) { create(:user) }
    let(:topic1) { create(:topic, user: user, permission: 'commons') }
    let(:topic2) { create(:topic, user: user, permission: 'commons') }

    it "notifies people following either topic (in-app; email if they allow it)" do
      FollowService.follow(topic1, follower, 'followed')
      create(:synapse, topic1: topic1, topic2: topic2, user: user, permission: 'commons')
      run_jobs
      notifications = Mailboxer::Notification.joins(:receipts).where(mailboxer_receipts: { receiver_id: follower.id })
      expect(notifications.count).to eq 1
    end

    it 'does not notify the person who made the connection' do
      FollowService.follow(topic1, user, 'followed')
      create(:synapse, topic1: topic1, topic2: topic2, user: user)
      run_jobs
      expect(Mailboxer::Receipt.where(receiver_id: user.id).count).to eq 0
    end

    it 'takes its permission from the map it defers to' do
      pending 'Synapse#set_perm_by_defer reads the map permission but never assigns it (issue draft 13)'
      map = create(:map, user: user, permission: 'private')
      synapse = create(:synapse, user: user, permission: 'commons', defer_to_map: map)
      expect(synapse.permission).to eq 'private'
    end
  end
end
