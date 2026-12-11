# frozen_string_literal: true

require 'rails_helper'

# Topic and synapse CRUD as the Backbone frontend calls it (unwrapped JSON).
RSpec.describe 'topics and synapses', type: :request do
  let(:owner) { create(:user) }
  let(:stranger) { create(:user) }
  let(:metacode) { create(:metacode) }

  before { allow(ActionCable.server).to receive(:broadcast) }

  describe 'POST /topics' do
    let(:attrs) { { name: 'New idea', desc: '', link: '', permission: 'commons', metacode_id: metacode.id } }

    it 'creates a topic owned by the signed-in user' do
      sign_in owner
      post_json '/topics', attrs
      expect(response).to have_http_status(:created)
      topic = Topic.find(json['id'])
      expect(topic).to have_attributes(name: 'New idea', user_id: owner.id, updated_by_id: owner.id)
    end

    it 'ignores a user_id in the body' do
      sign_in owner
      post_json '/topics', attrs.merge(user_id: stranger.id)
      expect(Topic.find(json['id']).user_id).to eq owner.id
    end

    it 'returns 422 for an invalid permission' do
      sign_in owner
      post_json '/topics', attrs.merge(permission: 'secret')
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'refuses logged-out users' do
      post_json '/topics', attrs
      expect_refused_logged_out
      expect(Topic.count).to eq 0
    end
  end

  describe 'GET /topics/:id' do
    it 'shows a public topic to logged-out users' do
      topic = create(:topic, user: owner, permission: 'public', name: 'Visible')
      get_json "/topics/#{topic.id}"
      expect(response).to have_http_status(:ok)
      expect(json['name']).to eq 'Visible'
    end

    it "refuses someone else's private topic" do
      topic = create(:topic, user: owner, permission: 'private')
      sign_in stranger
      get_json "/topics/#{topic.id}"
      expect_refused_logged_in
    end
  end

  describe 'PATCH /topics/:id' do
    it 'lets the owner rename it' do
      topic = create(:topic, user: owner, permission: 'public')
      sign_in owner
      patch_json "/topics/#{topic.id}", name: 'Renamed'
      expect(response).to have_http_status(:no_content)
      expect(topic.reload.name).to eq 'Renamed'
    end

    it "lets anyone signed in edit a commons topic, recording them as updater" do
      topic = create(:topic, user: owner, permission: 'commons')
      sign_in stranger
      patch_json "/topics/#{topic.id}", name: 'Improved'
      expect(response).to have_http_status(:no_content)
      expect(topic.reload).to have_attributes(name: 'Improved', updated_by_id: stranger.id)
    end

    it "refuses edits to someone else's public topic" do
      topic = create(:topic, user: owner, permission: 'public', name: 'Original')
      sign_in stranger
      patch_json "/topics/#{topic.id}", name: 'Hijacked'
      expect_refused_logged_in
      expect(topic.reload.name).to eq 'Original'
    end

    it "uses the map's edit rights for a topic that defers to it" do
      map = create(:map, user: owner, permission: 'public')
      topic = create(:topic, user: owner, permission: 'commons', defer_to_map: map, name: 'Original')
      sign_in stranger
      patch_json "/topics/#{topic.id}", name: 'Hijacked'
      expect_refused_logged_in
      expect(topic.reload.name).to eq 'Original'
    end
  end

  describe 'DELETE /topics/:id' do
    it 'lets the owner delete it' do
      topic = create(:topic, user: owner)
      sign_in owner
      delete_json "/topics/#{topic.id}"
      expect(response).to have_http_status(:no_content)
      expect(Topic.exists?(topic.id)).to be false
    end

    it 'refuses anyone else, even on a commons topic' do
      topic = create(:topic, user: owner, permission: 'commons')
      sign_in stranger
      delete_json "/topics/#{topic.id}"
      expect_refused_logged_in
      expect(Topic.exists?(topic.id)).to be true
    end

    it 'lets an admin delete it' do
      topic = create(:topic, user: owner)
      sign_in create(:user, admin: true)
      delete_json "/topics/#{topic.id}"
      expect(Topic.exists?(topic.id)).to be false
    end
  end

  describe 'POST /synapses' do
    let(:topic1) { create(:topic, user: owner, permission: 'commons') }
    let(:topic2) { create(:topic, user: owner, permission: 'commons') }
    let(:attrs) do
      { desc: 'leads to', category: 'from-to', permission: 'commons', topic1_id: topic1.id, topic2_id: topic2.id }
    end

    it 'connects two visible topics' do
      sign_in stranger
      post_json '/synapses', attrs
      expect(response).to have_http_status(:created)
      expect(Synapse.find(json['id'])).to have_attributes(desc: 'leads to', user_id: stranger.id,
                                                          topic1_id: topic1.id, topic2_id: topic2.id)
    end

    it "refuses to connect to someone else's private topic" do
      hidden = create(:topic, user: owner, permission: 'private')
      sign_in stranger
      post_json '/synapses', attrs.merge(topic2_id: hidden.id)
      expect_refused_logged_in
      expect(Synapse.count).to eq 0
    end

    it 'returns 422 for an invalid category' do
      sign_in owner
      post_json '/synapses', attrs.merge(category: 'sideways')
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'PATCH and DELETE /synapses/:id' do
    let(:synapse) { create(:synapse, user: owner, permission: 'public', desc: 'original') }

    it 'lets the owner relabel and delete it' do
      sign_in owner
      patch_json "/synapses/#{synapse.id}", desc: 'relabelled'
      expect(response).to have_http_status(:no_content)
      expect(synapse.reload.desc).to eq 'relabelled'
      delete_json "/synapses/#{synapse.id}"
      expect(Synapse.exists?(synapse.id)).to be false
    end

    it "refuses edits to someone else's public synapse" do
      sign_in stranger
      patch_json "/synapses/#{synapse.id}", desc: 'hijacked'
      expect_refused_logged_in
      expect(synapse.reload.desc).to eq 'original'
    end
  end
end
