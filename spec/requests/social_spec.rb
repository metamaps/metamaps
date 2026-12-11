# frozen_string_literal: true

require 'rails_helper'

# Stars, follows, in-app notifications and the email unsubscribe links.
RSpec.describe 'stars, follows and notifications', type: :request do
  let!(:default_metacodes) { create_default_metacodes }
  let(:owner) { create(:user) }
  let(:fan) { create(:user) }
  let(:map) { create(:map, user: owner, permission: 'public') }
  let(:topic) { create(:topic, user: owner, permission: 'public') }

  before { allow(ActionCable.server).to receive(:broadcast) }

  describe 'starring a map' do
    it 'stars and unstars' do
      sign_in fan
      post_json "/maps/#{map.id}/star"
      expect(response).to have_http_status(:ok)
      expect(Star.where(map: map, user: fan).count).to eq 1
      post_json "/maps/#{map.id}/star" # starring twice doesn't duplicate
      expect(Star.where(map: map, user: fan).count).to eq 1
      post_json "/maps/#{map.id}/unstar"
      expect(Star.where(map: map, user: fan).count).to eq 0
    end

    it 'refuses logged-out users' do
      post_json "/maps/#{map.id}/star"
      expect(Star.count).to eq 0
    end

    it "refuses starring a private map you can't see" do
      pending 'MapPolicy#star? only checks that someone is signed in (issue draft 14)'
      private_map = create(:map, user: owner, permission: 'private')
      sign_in fan
      post_json "/maps/#{private_map.id}/star"
      expect(Star.count).to eq 0
    end
  end

  describe 'following maps and topics' do
    %w[map topic].each do |kind|
      it "follows and unfollows a #{kind}" do
        entity = send(kind)
        sign_in fan
        post_json "/#{kind}s/#{entity.id}/follow"
        expect(response).to have_http_status(:ok)
        follow = Follow.find_by!(followed: entity, user: fan)
        expect(follow.follow_reason.followed).to be true
        post_json "/#{kind}s/#{entity.id}/unfollow"
        expect(follow.reload.muted).to be true
      end

      it "unfollows a #{kind} from the link in an email" do
        entity = send(kind)
        FollowService.follow(entity, fan, 'followed')
        sign_in fan
        get "/#{kind}s/#{entity.id}/unfollow_from_email"
        expect(response).to have_http_status(:redirect)
        expect(Follow.find_by!(followed: entity, user: fan).muted).to be true
      end
    end

    it "refuses following a private map you can't see" do
      private_map = create(:map, user: owner, permission: 'private')
      sign_in fan
      post_json "/maps/#{private_map.id}/follow"
      expect(Follow.where(user: fan).count).to eq 0
    end
  end

  describe 'in-app notifications' do
    let(:requester) { create(:user, name: 'requester') }
    let(:private_map) { create(:map, user: owner, permission: 'private', name: 'Secret plans') }

    before do
      AccessRequest.create!(user: requester, map: private_map)
      run_jobs # the access-request notification is sent from a background job
    end

    it 'lists a new access request in the owner\'s notifications' do
      sign_in owner
      get_json '/notifications'
      expect(response).to have_http_status(:ok)
      expect(json.length).to eq 1
      expect(json.first.to_s).to include('Secret plans')
      expect(json.first['is_read']).to be false
    end

    it 'shows the notifications page' do
      sign_in owner
      get '/notifications'
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('requester')
    end

    it 'marks a notification read and unread' do
      sign_in owner
      get_json '/notifications'
      id = json.first['id']
      put_json "/notifications/#{id}/mark_read"
      expect(json['is_read']).to be true
      put_json "/notifications/#{id}/mark_unread"
      expect(json['is_read']).to be false
    end

    it "doesn't show the owner's notifications to anyone else" do
      sign_in requester
      get_json '/notifications'
      expect(json).to eq []
    end
  end

  describe 'unsubscribing from emails (link in every email)' do
    it 'turns emails off for a signed-in user' do
      sign_in fan
      get '/notifications/unsubscribe'
      expect(response).to redirect_to(edit_user_path(fan))
      expect(fan.reload.emails_allowed).to be false
    end

    it 'tells an already-unsubscribed user so' do
      fan.update!(emails_allowed: false)
      sign_in fan
      get '/notifications/unsubscribe'
      expect(flash[:notice]).to eq 'You were already unsubscribed from emails.'
    end

    it 'asks a logged-out user to log in first, then comes back' do
      pending 'check_if_already_unsubscribed! runs after the redirect and calls nil.emails_allowed (issue draft 14)'
      get '/notifications/unsubscribe'
      expect(response).to redirect_to('/login?redirect_to=/notifications/unsubscribe')
    end
  end
end
