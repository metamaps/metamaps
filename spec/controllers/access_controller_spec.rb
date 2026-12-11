# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AccessController, type: :controller do
  let(:owner) { create(:user) }
  let(:map) { create(:map, user: owner, permission: :private) }
  let(:requester) { create(:user) }
  let!(:request_for_map) { create(:access_request, map: map, user: requester) }
  let!(:request_for_other_map) { create(:access_request, map: create(:map, permission: :private)) }

  before :each do
    sign_in owner
  end

  describe 'GET #approve_access' do
    it 'approves a request for this map' do
      expect do
        get :approve_access, params: { id: map.id, request_id: request_for_map.id }
      end.to change(UserMap, :count).by(1)
      expect(request_for_map.reload.approved).to be true
      expect(map.reload.collaborators).to include requester
      expect(response).to redirect_to map_path(map)
    end

    it 'only finds requests for this map' do
      expect do
        get :approve_access, params: { id: map.id, request_id: request_for_other_map.id }
      end.to raise_error(ActiveRecord::RecordNotFound)
      expect(request_for_other_map.reload.answered).to be_falsey
      expect(UserMap.count).to eq 0
    end
  end

  describe 'GET #deny_access' do
    it 'denies a request for this map' do
      get :deny_access, params: { id: map.id, request_id: request_for_map.id }
      expect(request_for_map.reload.answered).to be true
      expect(request_for_map.approved).to be false
      expect(response).to redirect_to map_path(map)
    end

    it 'only finds requests for this map' do
      expect do
        get :deny_access, params: { id: map.id, request_id: request_for_other_map.id }
      end.to raise_error(ActiveRecord::RecordNotFound)
      expect(request_for_other_map.reload.answered).to be_falsey
    end
  end

  context 'when signed in as someone who does not own the map' do
    before :each do
      sign_in create(:user)
    end

    it 'does not approve the request' do
      get :approve_access, params: { id: map.id, request_id: request_for_map.id }
      expect(request_for_map.reload.answered).to be_falsey
      expect(response).to have_http_status(:redirect)
    end
  end
end
