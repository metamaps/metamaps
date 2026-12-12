# frozen_string_literal: true

require 'rails_helper'

# config/initializers/rack_attack.rb
RSpec.describe 'rate limits', type: :request do
  let!(:default_metacodes) { create_default_metacodes }
  let(:user) { create(:user) }

  around { |example| Timecop.freeze { example.run } }

  def log_in(email, ip: '10.0.0.1')
    post '/login', params: { user: { email: email, password: 'wrong' } }, headers: { 'REMOTE_ADDR' => ip }
  end

  it 'allows 5 login attempts per IP every 20 seconds' do
    5.times { |i| log_in("person#{i}@example.com") }
    expect(response).not_to have_http_status(:too_many_requests)
    log_in('someone@example.com')
    expect(response).to have_http_status(:too_many_requests)
  end

  it 'allows 5 login attempts per email every 20 seconds, from any IP' do
    5.times { |i| log_in(user.email, ip: "10.0.0.#{i + 1}") }
    expect(response).not_to have_http_status(:too_many_requests)
    log_in(user.email.upcase, ip: '10.0.0.99')
    expect(response).to have_http_status(:too_many_requests)
  end

  it 'allows 5 URL title lookups per second' do
    sign_in user
    5.times { get '/hacks/load_url_title', params: { url: 'http://127.0.0.1/' } }
    expect(response).to have_http_status(:ok)
    get '/hacks/load_url_title', params: { url: 'http://127.0.0.1/' }
    expect(response).to have_http_status(:too_many_requests)
  end
end

RSpec.describe 'GET /hacks/load_url_title', type: :request do
  let!(:default_metacodes) { create_default_metacodes }
  let(:user) { create(:user) }
  let(:page) { instance_double(Net::HTTPOK, code: '200', body: '<html><title>Hello</title></html>') }

  # the rate limits are covered above
  before { Rack::Attack.enabled = false }
  after { Rack::Attack.enabled = true }

  def lookup(url)
    get '/hacks/load_url_title', params: { url: url }
    JSON.parse(response.body)
  end

  it 'needs a signed-in user' do
    expect(Net::HTTP).not_to receive(:start)
    get '/hacks/load_url_title', params: { url: 'https://example.com/' }
    expect(response).to redirect_to(sign_in_path)
  end

  context 'signed in' do
    before { sign_in user }

    it 'returns the page title' do
      allow(Addrinfo).to receive(:getaddrinfo).and_return([Addrinfo.ip('93.184.215.14')])
      allow(page).to receive(:[]).with('content-type').and_return('text/html; charset=utf-8')
      expect(Net::HTTP).to receive(:start).with('example.com', 443, hash_including(use_ssl: true)).and_return(page)
      expect(lookup('https://example.com/')).to include('success' => true, 'title' => 'Hello')
    end

    it 'refuses local, private and metadata addresses without fetching them' do
      expect(Net::HTTP).not_to receive(:start)
      %w[http://127.0.0.1/ http://localhost:3000/ http://10.0.0.5/ http://192.168.1.1/
         http://169.254.169.254/latest/meta-data/ http://[::1]/ http://[::ffff:127.0.0.1]/
         http://0.0.0.0/].each do |url|
        expect(lookup(url)).to eq('success' => false), url
      end
    end

    it 'refuses other schemes' do
      expect(Net::HTTP).not_to receive(:start)
      expect(lookup('file:///etc/passwd')).to eq('success' => false)
      expect(lookup('ftp://example.com/')).to eq('success' => false)
    end

    it 'gives up after 5 redirects' do
      allow(Addrinfo).to receive(:getaddrinfo).and_return([Addrinfo.ip('93.184.215.14')])
      redirect = instance_double(Net::HTTPMovedPermanently, code: '301')
      allow(redirect).to receive(:[]).with('location').and_return('/again')
      expect(Net::HTTP).to receive(:start).exactly(6).times.and_return(redirect)
      expect(lookup('https://example.com/')).to eq('success' => false)
    end
  end
end
