# frozen_string_literal: true

# Request specs that talk to the app the way the Backbone frontend does:
# unwrapped JSON bodies with JSON content type and accept headers.
module RequestHelpers
  JSON_HEADERS = { 'CONTENT_TYPE' => 'application/json', 'ACCEPT' => 'application/json' }.freeze

  # GET takes query params (a GET body would be ignored); the other verbs send a JSON body
  def get_json(path, query = nil)
    get path, params: query, headers: JSON_HEADERS
  end

  %i[post patch put delete].each do |verb|
    define_method("#{verb}_json") do |path, body = nil|
      send(verb, path, params: body&.to_json, headers: JSON_HEADERS)
    end
  end

  def json
    JSON.parse(response.body)
  end

  # what an unauthorized request gets today (see issue draft 02): a redirect, not 401/403
  def expect_refused_logged_in
    expect(response).to redirect_to(root_path)
  end

  def expect_refused_logged_out
    expect(response).to redirect_to(sign_in_path)
  end
end

RSpec.configure do |config|
  config.include RequestHelpers, type: :request
  config.include Devise::Test::IntegrationHelpers, type: :request
end
