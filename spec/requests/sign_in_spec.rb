# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'signing in and out', type: :request do
  let(:password) { 'toolsplusconsciousness' }
  # new users copy these default metacodes into their settings (UserPreference),
  # and the logged-in layout assumes the list isn't empty
  let!(:default_metacodes) do
    %w[Action Aim Idea Question Note Wildcard Subject].map { |name| create(:metacode, name: name) }
  end
  let!(:user) { create(:user, password: password, password_confirmation: password) }

  def log_in(email: user.email, pass: password, headers: {})
    post '/login', params: { user: { email: email, password: pass } }, headers: headers
  end

  it 'renders the login page' do
    get '/login'
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('user[email]', 'user[password]')
  end

  it 'signs in with a valid email and password and goes home' do
    log_in
    expect(response).to redirect_to(root_path)

    get '/'
    expect(response.body).to include("Metamaps.ServerData.ActiveMapper = {\"id\":#{user.id}")
  end

  it 'sets the signed cookies that ActionCable authenticates with' do
    log_in
    expect(response.cookies['user.id']).to be_present
    expect(response.cookies['user.expires_at']).to be_present
  end

  it 'returns to the page given in ?redirect_to' do
    get '/login', params: { redirect_to: '/explore/featured' }
    log_in
    expect(response).to redirect_to('/explore/featured')
  end

  it 'returns to the referring page' do
    log_in(headers: { 'HTTP_REFERER' => 'http://www.example.com/explore/active' })
    expect(response).to redirect_to('http://www.example.com/explore/active')
  end

  it 'does not sign in with the wrong password' do
    log_in(pass: 'wrong password')
    expect(response).not_to redirect_to(root_path)

    get '/'
    expect(response.body).not_to include("Metamaps.ServerData.ActiveMapper = {\"id\":#{user.id}")
  end

  it 'signs out' do
    log_in
    get '/logout'
    expect(response).to have_http_status(:redirect)

    get '/'
    expect(response.body).not_to include("Metamaps.ServerData.ActiveMapper = {\"id\":#{user.id}")
  end
end
