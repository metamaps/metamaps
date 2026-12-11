# frozen_string_literal: true

require 'rails_helper'

# Maps, mappings (topics/synapses placed on maps) and map chat messages,
# as the Backbone frontend calls them.
RSpec.describe 'maps, mappings and messages', type: :request do
  let(:owner) { create(:user) }
  let(:collaborator) { create(:user) }
  let(:stranger) { create(:user) }

  before { allow(ActionCable.server).to receive(:broadcast) }

  def map_with(permission)
    create(:map, user: owner, permission: permission).tap do |map|
      UserMap.create!(map: map, user: collaborator)
    end
  end

  describe 'POST /maps (the create-map dialog)' do
    it 'creates a map owned by the signed-in user and returns it' do
      sign_in owner
      post_json '/maps', name: 'New map', desc: 'about it', permission: 'private'
      expect(response).to have_http_status(:ok) # not 201 (see issue draft 01)
      map = Map.find(json['id'])
      expect(map).to have_attributes(name: 'New map', desc: 'about it', permission: 'private',
                                     user_id: owner.id, arranged: false)
    end

    it 'answers an invalid map with HTTP 200 and the string "invalid params" (issue draft 01)' do
      sign_in owner
      post_json '/maps', name: '', permission: 'public'
      expect(response).to have_http_status(:ok)
      expect(response.body).to eq 'invalid params'
      expect(Map.count).to eq 0
    end

    it 'refuses logged-out users' do
      post_json '/maps', name: 'New map', permission: 'public'
      expect_refused_logged_out
    end
  end

  describe 'GET /maps/new' do
    it 'creates an "Untitled Map" and opens it with ?new' do
      sign_in owner
      get '/maps/new'
      map = Map.last
      expect(response).to redirect_to("/maps/#{map.id}?new")
      expect(map).to have_attributes(name: 'Untitled Map', permission: 'public', user_id: owner.id)
    end
  end

  describe 'PATCH /maps/:id' do
    it 'lets the owner rename it and change its permission' do
      map = map_with('public')
      sign_in owner
      patch_json "/maps/#{map.id}", name: 'Renamed', permission: 'private'
      expect(response).to have_http_status(:no_content)
      expect(map.reload).to have_attributes(name: 'Renamed', permission: 'private')
    end

    it 'lets a collaborator edit it' do
      map = map_with('private')
      sign_in collaborator
      patch_json "/maps/#{map.id}", desc: 'collaborator notes'
      expect(map.reload.desc).to eq 'collaborator notes'
    end

    it "refuses a stranger on a public map" do
      map = map_with('public')
      sign_in stranger
      patch_json "/maps/#{map.id}", name: 'Hijacked'
      expect_refused_logged_in
      expect(map.reload.name).not_to eq 'Hijacked'
    end
  end

  describe 'DELETE /maps/:id' do
    it 'lets only the owner delete it' do
      map = map_with('commons')
      sign_in collaborator
      delete_json "/maps/#{map.id}"
      expect(Map.exists?(map.id)).to be true
      sign_in owner
      delete_json "/maps/#{map.id}"
      expect(response).to have_http_status(:no_content)
      expect(Map.exists?(map.id)).to be false
    end
  end

  describe 'GET /maps/:id and /maps/:id/contains.json (loading a map)' do
    let(:map) { map_with('public') }
    let!(:visible) { create(:topic, user: owner, permission: 'public', name: 'Visible') }
    let!(:hidden) { create(:topic, user: owner, permission: 'private', name: 'Hidden') }

    before do
      create(:mapping, map: map, mappable: visible, user: owner)
      create(:mapping, map: map, mappable: hidden, user: owner)
    end

    it 'renders the map page for logged-out users on a public map' do
      get "/maps/#{map.id}"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Metamaps.ServerData.ActiveMap')
    end

    it "only returns topics the viewer can see" do
      sign_in stranger
      get_json "/maps/#{map.id}/contains"
      expect(json['topics'].map { |t| t['name'] }).to eq ['Visible']
      expect(json.keys).to include('map', 'topics', 'synapses', 'mappings', 'mappers', 'collaborators',
                                   'messages', 'stars', 'requests')
    end

    it "returns the owner's private topics to the owner" do
      sign_in owner
      get_json "/maps/#{map.id}/contains"
      expect(json['topics'].map { |t| t['name'] }).to match_array %w[Visible Hidden]
    end

    it "still includes the mapping of a topic the viewer can't see (current behaviour)" do
      sign_in stranger
      get_json "/maps/#{map.id}/contains"
      expect(json['mappings'].map { |m| m['mappable_id'] }).to include(hidden.id)
    end

    it 'sends logged-in strangers on a private map to the request-access page' do
      private_map = map_with('private')
      sign_in stranger
      get "/maps/#{private_map.id}"
      expect(response).to redirect_to(request_access_map_path(private_map))
    end

    it 'lets a collaborator open a private map' do
      private_map = map_with('private')
      sign_in collaborator
      get_json "/maps/#{private_map.id}/contains"
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'POST /mappings (putting a topic on a map)' do
    let(:topic) { create(:topic, user: owner, permission: 'commons') }
    let(:attrs) { ->(map) { { map_id: map.id, mappable_type: 'Topic', mappable_id: topic.id, xloc: 10, yloc: -20 } } }

    it 'lets a collaborator add to a private map' do
      map = map_with('private')
      sign_in collaborator
      post_json '/mappings', attrs.call(map)
      expect(response).to have_http_status(:created)
      expect(Mapping.find(json['id'])).to have_attributes(xloc: 10, yloc: -20, user_id: collaborator.id)
    end

    it 'lets anyone signed in add to a commons map' do
      map = map_with('commons')
      sign_in stranger
      post_json '/mappings', attrs.call(map)
      expect(response).to have_http_status(:created)
    end

    it 'refuses a stranger on a public map' do
      map = map_with('public')
      sign_in stranger
      post_json '/mappings', attrs.call(map)
      expect_refused_logged_in
      expect(Mapping.count).to eq 0
    end
  end

  describe 'PATCH and DELETE /mappings/:id' do
    let(:map) { map_with('private') }
    let(:mapping) { create(:mapping, map: map, user: owner, xloc: 0, yloc: 0) }

    it 'lets a collaborator move a topic' do
      sign_in collaborator
      patch_json "/mappings/#{mapping.id}", xloc: 300, yloc: 40
      expect(response).to have_http_status(:no_content)
      expect(mapping.reload).to have_attributes(xloc: 300, yloc: 40, updated_by_id: collaborator.id)
    end

    it 'lets a collaborator remove it from the map' do
      sign_in collaborator
      delete_json "/mappings/#{mapping.id}"
      expect(response).to have_http_status(:no_content)
      expect(Mapping.exists?(mapping.id)).to be false
    end

    it 'refuses moves from someone who cannot edit the map' do
      sign_in stranger
      patch_json "/mappings/#{mapping.id}", xloc: 300
      expect_refused_logged_in
      expect(mapping.reload.xloc).to eq 0
    end

    it 'refuses moving a synapse mapping' do
      synapse_mapping = create(:mapping, map: map, user: owner, mappable: create(:synapse, user: owner))
      sign_in owner
      patch_json "/mappings/#{synapse_mapping.id}", xloc: 300
      expect_refused_logged_in
    end
  end

  describe 'POST /messages (map chat)' do
    it 'posts a message on a map the user can see' do
      map = map_with('public')
      sign_in stranger
      post_json '/messages', resource_id: map.id, resource_type: 'Map', message: 'hello'
      expect(response).to have_http_status(:created)
      expect(Message.find(json['id'])).to have_attributes(message: 'hello', user_id: stranger.id, resource_id: map.id)
    end

    it 'broadcasts the new message to the map' do
      sent = capture_broadcasts
      map = map_with('public')
      sign_in stranger
      post_json '/messages', resource_id: map.id, resource_type: 'Map', message: 'hello'
      expect(sent.map(&:first)).to include("map_#{map.id}")
    end

    it "refuses messages on a private map the user can't see" do
      map = map_with('private')
      sign_in stranger
      post_json '/messages', resource_id: map.id, resource_type: 'Map', message: 'hello'
      expect_refused_logged_in
      expect(Message.count).to eq 0
    end

    it 'lets only the author edit a message' do
      map = map_with('public')
      message = Message.create!(user: owner, resource: map, message: 'original')
      sign_in stranger
      patch_json "/messages/#{message.id}", message: 'hijacked'
      expect_refused_logged_in
      sign_in owner
      patch_json "/messages/#{message.id}", message: 'edited'
      expect(message.reload.message).to eq 'edited'
    end
  end
end
