# frozen_string_literal: true

require 'rails_helper'

# Policy scopes decide what each person can list and search. Nothing else in the
# suite exercises them directly.
RSpec.describe 'policy scopes' do
  let(:owner) { create(:user) }
  let(:collaborator) { create(:user) }
  let(:stranger) { create(:user) }

  let!(:commons_map) { create(:map, user: owner, permission: 'commons') }
  let!(:public_map) { create(:map, user: owner, permission: 'public') }
  let!(:private_map) { create(:map, user: owner, permission: 'private') }
  let!(:shared_map) { create(:map, user: owner, permission: 'private') }

  before do
    allow(ActionCable.server).to receive(:broadcast)
    UserMap.create!(map: shared_map, user: collaborator)
  end

  def scoped(user, model)
    Pundit.policy_scope!(user, model).to_a
  end

  describe MapPolicy::Scope do
    it 'shows logged-out users only commons and public maps' do
      expect(scoped(nil, Map)).to match_array [commons_map, public_map]
    end

    it "shows a collaborator the private maps shared with them, but not other private maps" do
      expect(scoped(collaborator, Map)).to match_array [commons_map, public_map, shared_map]
    end

    it 'shows the owner all their maps' do
      expect(scoped(owner, Map)).to match_array [commons_map, public_map, private_map, shared_map]
    end
  end

  describe TopicPolicy::Scope do
    let!(:public_topic) { create(:topic, user: owner, permission: 'public') }
    let!(:private_topic) { create(:topic, user: owner, permission: 'private') }
    let!(:deferring_topic) { create(:topic, user: owner, permission: 'commons', defer_to_map: shared_map) }

    it 'shows logged-out users only commons and public topics' do
      # the deferring topic took its map's private permission
      expect(scoped(nil, Topic)).to match_array [public_topic]
    end

    it 'shows a collaborator topics that defer to maps shared with them' do
      expect(scoped(collaborator, Topic)).to match_array [public_topic, deferring_topic]
    end

    it 'shows the owner their private topics' do
      expect(scoped(owner, Topic)).to match_array [public_topic, private_topic, deferring_topic]
    end

    it 'hides private topics from strangers' do
      expect(scoped(stranger, Topic)).to match_array [public_topic]
    end
  end

  describe SynapsePolicy::Scope do
    let!(:public_synapse) { create(:synapse, user: owner, permission: 'public') }
    let!(:private_synapse) { create(:synapse, user: owner, permission: 'private') }

    it 'hides private synapses from strangers and logged-out users' do
      expect(scoped(nil, Synapse)).to match_array [public_synapse]
      expect(scoped(stranger, Synapse)).to match_array [public_synapse]
    end

    it 'shows the owner their private synapses' do
      expect(scoped(owner, Synapse)).to match_array [public_synapse, private_synapse]
    end
  end

  describe MappingPolicy::Scope do
    let!(:on_public) { create(:mapping, map: public_map, user: owner) }
    let!(:on_private) { create(:mapping, map: private_map, user: owner) }
    let!(:on_shared) { create(:mapping, map: shared_map, user: owner) }

    it 'follows map visibility' do
      expect(scoped(nil, Mapping)).to match_array [on_public]
      expect(scoped(collaborator, Mapping)).to match_array [on_public, on_shared]
      expect(scoped(owner, Mapping)).to match_array [on_public, on_private, on_shared]
    end
  end

  describe MessagePolicy::Scope do
    let!(:on_public) { Message.create!(user: owner, resource: public_map, message: 'hi') }
    let!(:on_private) { Message.create!(user: owner, resource: private_map, message: 'secret') }
    let!(:on_shared) { Message.create!(user: owner, resource: shared_map, message: 'team') }

    it 'follows map visibility' do
      pending "the scope joins :map, but Message only has a polymorphic :resource, so it raises (nothing calls it yet)"
      expect(scoped(nil, Message)).to match_array [on_public]
      expect(scoped(collaborator, Message)).to match_array [on_public, on_shared]
      expect(scoped(owner, Message)).to match_array [on_public, on_private, on_shared]
    end
  end
end
