# frozen_string_literal: true

require 'rails_helper'

# Slack webhooks fire from Event#notify_webhooks! (a background job). These check
# they would work if a map had a webhook configured, without calling Slack.
RSpec.describe Event, type: :model do
  let(:user) { create(:user, name: 'alice') }
  let(:map) { create(:map, user: user, name: 'Climate plan') }
  let(:topic) { create(:topic, user: user, name: 'Bike lanes') }
  let!(:webhook) do
    Webhook.create!(hookable: map, kind: 'slack', uri: 'https://hooks.slack.test/abc', channel: '#maps',
                    event_types: %w[topic_added_to_map synapse_added_to_map topic_moved_on_map])
  end
  let!(:posts) do
    sent = []
    allow(HTTParty).to receive(:post) { |uri, options| sent << [uri, JSON.parse(options[:body])] }
    sent
  end

  before { allow(ActionCable.server).to receive(:broadcast) }

  it 'posts a Slack message when a topic is added to a map with a webhook' do
    create(:mapping, map: map, mappable: topic, user: user)
    run_jobs
    uri, body = posts.last
    expect(uri).to eq 'https://hooks.slack.test/abc'
    expect(body['text']).to include('Bike lanes', 'alice', 'Climate plan', "/maps/#{map.id}")
    expect(body).to include('username' => 'Metamaps Bot', 'channel' => '#maps')
  end

  it 'posts for a synapse added to the map' do
    synapse = create(:synapse, user: user)
    create(:mapping, map: map, mappable: synapse, user: user)
    run_jobs
    expect(posts.map { |_, body| body['text'] }.join).to include(synapse.topic1.name)
  end

  it 'only posts for the event types the webhook asked for' do
    mapping = create(:mapping, map: map, mappable: topic, user: user)
    run_jobs
    posts.clear
    mapping.destroy # topic_removed_from_map is not in event_types
    run_jobs
    expect(posts).to be_empty
  end

  it 'posts nothing for maps without a webhook' do
    other_map = create(:map, user: user)
    create(:mapping, map: other_map, mappable: topic, user: user)
    run_jobs
    expect(posts).to be_empty
  end
end
