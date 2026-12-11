# frozen_string_literal: true

require 'rails_helper'

# the POST routes are exercised as a request spec so they go through the
# real router, the same way the notifications page calls them (remote: true)
RSpec.describe 'access request approval', type: :request do
  include Devise::Test::IntegrationHelpers

  let(:owner) { create(:user) }
  let(:map) { create(:map, user: owner, permission: :private) }
  let(:requester) { create(:user) }
  let!(:request_for_map) { create(:access_request, map: map, user: requester) }
  let!(:request_for_other_map) { create(:access_request, map: create(:map, permission: :private)) }

  before :each do
    sign_in owner
  end

  describe 'POST /maps/:id/approve_access/:request_id' do
    it 'approves a request for this map' do
      expect do
        post approve_access_post_map_path(id: map.id, request_id: request_for_map.id), xhr: true
      end.to change(UserMap, :count).by(1)
      expect(response).to have_http_status(:ok)
      expect(request_for_map.reload.approved).to be true
    end

    it 'only finds requests for this map' do
      post approve_access_post_map_path(id: map.id, request_id: request_for_other_map.id), xhr: true
      expect(response).to have_http_status(:not_found)
      expect(request_for_other_map.reload.answered).to be_falsey
      expect(UserMap.count).to eq 0
    end
  end

  describe 'POST /maps/:id/deny_access/:request_id' do
    it 'denies a request for this map' do
      post deny_access_post_map_path(id: map.id, request_id: request_for_map.id), xhr: true
      expect(response).to have_http_status(:ok)
      expect(request_for_map.reload.answered).to be true
      expect(request_for_map.approved).to be false
    end

    it 'only finds requests for this map' do
      post deny_access_post_map_path(id: map.id, request_id: request_for_other_map.id), xhr: true
      expect(response).to have_http_status(:not_found)
      expect(request_for_other_map.reload.answered).to be_falsey
    end
  end
end
