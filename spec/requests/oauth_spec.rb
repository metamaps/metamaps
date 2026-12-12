# frozen_string_literal: true

require 'rails_helper'

# The OAuth authorization code flow, end to end: consent page, code, token, API call.
RSpec.describe 'OAuth apps', type: :request do
  let(:password) { 'toolsplusconsciousness' }
  # new users copy these default metacodes into their settings
  let!(:default_metacodes) do
    %w[Action Aim Idea Question Note Wildcard Subject].map { |name| create(:metacode, name: name) }
  end
  let!(:user) { create(:user, password: password, password_confirmation: password) }
  let(:redirect_uri) { 'https://client.example/callback' }
  let!(:client) do
    Doorkeeper::Application.create!(name: 'Client', redirect_uri: redirect_uri, scopes: '')
  end
  let(:authorize_params) do
    { client_id: client.uid, redirect_uri: redirect_uri, response_type: 'code', state: 'xyz' }
  end

  before do
    post '/login', params: { user: { email: user.email, password: password } }
  end

  def code_from(location)
    Rack::Utils.parse_query(URI.parse(location).query)
  end

  it 'asks for consent, issues a code and a token, and the token works on the API' do
    get '/oauth/authorize', params: authorize_params
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Client', 'name="client_id"', 'name="code_challenge"', 'your private maps')

    post '/oauth/authorize', params: authorize_params
    query = code_from(response.location)
    expect(response.location).to start_with(redirect_uri)
    expect(query['state']).to eq 'xyz'

    post '/oauth/token', params: {
      grant_type: 'authorization_code', code: query['code'], redirect_uri: redirect_uri,
      client_id: client.uid, client_secret: client.secret
    }
    expect(response).to have_http_status(:ok)
    token = JSON.parse(response.body)['access_token']
    expect(token).to be_present

    get '/api/v2/users/current', headers: { 'Authorization' => "Bearer #{token}" }
    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)['data']['id']).to eq user.id
  end

  it 'sends the user back with an error when they deny' do
    delete '/oauth/authorize', params: authorize_params
    expect(response.location).to start_with(redirect_uri)
    expect(code_from(response.location)['error']).to eq 'access_denied'
  end

  it 'refuses a token request without the client secret' do
    get '/oauth/authorize', params: authorize_params
    post '/oauth/authorize', params: authorize_params
    code = code_from(response.location)['code']
    post '/oauth/token', params: {
      grant_type: 'authorization_code', code: code, redirect_uri: redirect_uri, client_id: client.uid
    }
    expect(response).to have_http_status(:unauthorized)
  end
end
