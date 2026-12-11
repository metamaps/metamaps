# frozen_string_literal: true

require 'rails_helper'

# ActionCable carries realtime map edits. The connection authenticates from the
# signed user.id / user.expires_at cookies a Warden hook sets at login
# (config/initializers/warden_hooks.rb), so these specs log in for real and then
# open connections with those cookies. Works on Rails 5.0 (no Connection::TestCase).
RSpec.describe 'ActionCable', type: :request do
  let(:password) { 'toolsplusconsciousness' }
  let!(:default_metacodes) { create_default_metacodes }
  let(:user) { create(:user, password: password, password_confirmation: password) }

  def log_in(who = user)
    post '/login', params: { user: { email: who.email, password: password } }
  end

  def cookie_header
    cookies.to_hash.map { |name, value| "#{name}=#{value}" }.join('; ')
  end

  def open_connection(header = cookie_header)
    env = Rack::MockRequest.env_for('/cable', 'HTTP_COOKIE' => header, 'HTTP_HOST' => 'www.example.com')
    ApplicationCable::Connection.new(ActionCable.server, env).tap(&:connect)
  end

  describe ApplicationCable::Connection do
    it 'identifies the signed-in user from the login cookies' do
      log_in
      expect(open_connection.current_user).to eq user
    end

    it 'rejects a connection without cookies' do
      expect { open_connection('') }.to raise_error(ActionCable::Connection::Authorization::UnauthorizedError)
    end

    it 'rejects a connection once the 30-minute cookie expiry has passed' do
      log_in
      header = cookie_header
      Timecop.travel(31.minutes.from_now) do
        expect { open_connection(header) }.to raise_error(ActionCable::Connection::Authorization::UnauthorizedError)
      end
    end

    it 'rejects a forged (unsigned) user.id cookie' do
      expect { open_connection("user.id=#{user.id}") }.to raise_error(ActionCable::Connection::Authorization::UnauthorizedError)
    end

    it 'rejects the connection after logging out' do
      log_in
      get '/logout'
      expect { open_connection }.to raise_error(ActionCable::Connection::Authorization::UnauthorizedError)
    end
  end

  describe MapChannel do
    let(:owner) { create(:user) }

    # stream_from subscribes on the server's async pubsub; reset it so tests don't leak into each other
    after { ActionCable.server.restart }

    # what ActionCable::Connection::Subscriptions#add does with the client's identifier
    def subscribe(map, connection)
      allow(connection).to receive(:transmit) # there's no real websocket to send the confirmation on
      identifier = { channel: 'MapChannel', id: map.id }.to_json
      MapChannel.new(connection, identifier, ActiveSupport::JSON.decode(identifier).with_indifferent_access)
                .tap(&:subscribe_to_channel)
    end

    it 'streams a visible map, recording when the user arrives and leaves' do
      map = create(:map, user: owner, permission: 'public')
      log_in
      channel = subscribe(map, open_connection)
      expect(channel.send(:streams).map(&:first)).to include("map_#{map.id}")
      expect(Event.where(kind: 'user_present_on_map', map: map, user: user).count).to eq 1
      channel.unsubscribe_from_channel
      expect(Event.where(kind: 'user_not_present_on_map', map: map, user: user).count).to eq 1
    end

    it "doesn't stream a private map the user can't see" do
      map = create(:map, user: owner, permission: 'private')
      log_in
      channel = subscribe(map, open_connection)
      expect(channel.send(:streams)).to be_empty
      expect(Event.where(map: map).count).to eq 0
    end
  end
end
