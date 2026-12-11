# frozen_string_literal: true

require 'rails_helper'

# Map export, search/autocomplete, topic pages and the explore lists.
RSpec.describe 'export, search, topics and explore', type: :request do
  let!(:default_metacodes) { create_default_metacodes }
  let(:owner) { create(:user, name: 'owner') }
  let(:stranger) { create(:user, name: 'stranger') }
  let(:idea) { Metacode.find_by!(name: 'Idea') }

  before { allow(ActionCable.server).to receive(:broadcast) }

  # a public map: Solar -> Grid (public topics), plus a private topic only the owner sees
  let!(:map) { create(:map, user: owner, permission: 'public', name: 'Energy map') }
  let!(:solar) { create(:topic, user: owner, permission: 'public', name: 'Solar panels', metacode: idea) }
  let!(:grid) { create(:topic, user: owner, permission: 'public', name: 'Grid storage', metacode: idea) }
  let!(:secret) { create(:topic, user: owner, permission: 'private', name: 'Secret solar deal', metacode: idea) }
  let!(:link) { create(:synapse, user: owner, permission: 'public', topic1: solar, topic2: grid, desc: 'needs') }

  before do
    [solar, grid, secret].each_with_index do |topic, i|
      create(:mapping, map: map, mappable: topic, user: owner, xloc: i * 100, yloc: 0)
    end
    create(:mapping, map: map, mappable: link, user: owner)
  end

  describe 'GET /maps/:id/export' do
    it 'exports JSON with topics and synapses, hiding what the viewer cannot see' do
      sign_in stranger
      get "/maps/#{map.id}/export.json"
      expect(response).to have_http_status(:ok)
      names = json['topics'].map { |t| t['name'] }
      expect(names).to match_array ['Solar panels', 'Grid storage']
      expect(json['synapses'].first).to include('topic1' => solar.id, 'topic2' => grid.id)
    end

    it 'includes the owner\'s private topics for the owner' do
      sign_in owner
      get "/maps/#{map.id}/export.json"
      expect(json['topics'].map { |t| t['name'] }).to include('Secret solar deal')
    end

    it 'exports CSV with Topics and Synapses sections' do
      sign_in stranger
      get "/maps/#{map.id}/export.csv"
      expect(response).to have_http_status(:ok)
      expect(response.body.lines.first.strip).to eq 'Topics'
      expect(response.body).to include('Solar panels', 'Synapses', 'needs')
      expect(response.body).not_to include('Secret solar deal')
    end

    it 'exports Turtle (RDF) as text/turtle' do
      sign_in stranger
      get "/maps/#{map.id}/export.ttl"
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq 'text/turtle'
      expect(response.body).to include("d:topic_#{solar.id}", 'mm:Synapse')
    end

    it 'redirects /maps/:id.ttl to the export' do
      get "/maps/#{map.id}.ttl"
      expect(response).to redirect_to("/maps/#{map.id}/export.ttl")
    end

    it "refuses exporting a private map the viewer can't see" do
      private_map = create(:map, user: owner, permission: 'private')
      sign_in stranger
      get "/maps/#{private_map.id}/export.json"
      expect_refused_logged_in
    end
  end

  describe 'POST /maps/:id/events/:event' do
    it 'accepts "conversation"' do
      sign_in stranger
      post_json "/maps/#{map.id}/events/conversation"
      expect(response).to have_http_status(:ok)
      expect(Event.where(kind: 'conversation_started_on_map', map: map).count).to eq 1
    end

    it 'answers an unknown event with 200 and records nothing (issue draft 03: should be 400)' do
      sign_in stranger
      post_json "/maps/#{map.id}/events/dance"
      expect(response).to have_http_status(:ok)
      expect(Event.where(map: map, kind: 'conversation_started_on_map').count).to eq 0
    end
  end

  describe 'search' do
    def labels
      json.map { |r| r['label'] || r['name'] }
    end

    it 'finds topics by name, without private topics the searcher cannot see' do
      sign_in stranger
      get_json '/search/topics', term: 'solar'
      expect(labels).to eq ['Solar panels']
    end

    it 'finds the owner\'s private topics for the owner' do
      sign_in owner
      get_json '/search/topics', term: 'solar'
      expect(labels).to match_array ['Solar panels', 'Secret solar deal']
    end

    it 'finds maps and mappers' do
      sign_in stranger
      get_json '/search/maps', term: 'energy'
      expect(labels).to eq ['Energy map']
      get_json '/search/mappers', term: 'own'
      expect(labels).to include('owner')
    end

    it 'suggests existing connection labels' do
      sign_in stranger
      get_json '/search/synapses', term: 'nee'
      expect(json.map { |s| s['label'] || s['desc'] }).to include('needs')
    end

    it 'autocompletes topics when adding one to a map' do
      sign_in stranger
      get_json '/topics/autocomplete_topic', term: 'gri'
      expect(json.map { |t| t['label'] }).to eq ['Grid storage']
    end
  end

  describe 'topic pages' do
    it 'shows a public topic page logged out' do
      get "/topics/#{solar.id}"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Solar panels')
    end

    it 'returns the topic network: the topic, its relatives and their connections' do
      sign_in stranger
      get_json "/topics/#{solar.id}/network"
      expect(json['topic']['name']).to eq 'Solar panels'
      expect(json['relatives'].map { |t| t['name'] }).to match_array ['Solar panels', 'Grid storage']
      expect(json['synapses'].map { |s| s['desc'] }).to eq ['needs']
      expect(json['creators'].map { |u| u['name'] }).to include('owner')
    end

    it 'counts relatives by metacode' do
      sign_in stranger
      get_json "/topics/#{solar.id}/relative_numbers"
      expect(json).to eq(idea.id.to_s => 1)
    end
  end

  describe 'explore lists' do
    before do
      create(:map, user: owner, permission: 'private', name: 'Owner private')
      map.update!(featured: true)
      Star.create!(user: stranger, map: map)
    end

    it 'lists active (non-private, named) maps' do
      get_json '/explore/active'
      expect(json.map { |m| m['name'] }).to include('Energy map')
      expect(json.map { |m| m['name'] }).not_to include('Owner private')
    end

    it 'lists featured maps' do
      get_json '/explore/featured'
      expect(json.map { |m| m['name'] }).to eq ['Energy map']
    end

    it "lists the signed-in user's own and starred maps" do
      sign_in owner
      get_json '/explore/mine'
      expect(json.map { |m| m['name'] }).to match_array ['Energy map', 'Owner private']
      sign_in stranger
      get_json '/explore/starred'
      expect(json.map { |m| m['name'] }).to eq ['Energy map']
    end

    it "lists another mapper's maps, without their private ones" do
      sign_in stranger
      get_json "/explore/mapper/#{owner.id}"
      expect(json.map { |m| m['name'] }).to eq ['Energy map']
    end
  end
end
