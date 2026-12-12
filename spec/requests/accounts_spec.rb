# frozen_string_literal: true

require 'rails_helper'

# Sign-up, profile settings, password reset and the user endpoints.
# (Signing in and out is covered by sign_in_spec.rb.)
RSpec.describe 'accounts', type: :request do
  let(:password) { 'toolsplusconsciousness' }
  let!(:default_metacodes) { create_default_metacodes }
  let!(:inviter) { create(:user, code: 'inviteme', joinedwithcode: 'inviteme') }

  describe 'signing up (POST /users)' do
    let(:form) do
      { name: 'carol', email: 'carol@example.com', password: password,
        password_confirmation: password, joinedwithcode: 'inviteme' }
    end

    it 'creates the account with a valid invite code and signs the person in' do
      post '/users', params: { user: form }
      carol = User.find_by!(email: 'carol@example.com')
      expect(carol.name).to eq 'carol'
      expect(carol.generation).to eq inviter.reload.generation + 1
      expect(carol.code).to be_present
      expect(response).to have_http_status(:redirect)
      get '/'
      expect(response.body).to include("Metamaps.ServerData.ActiveMapper = {\"id\":#{carol.id}")
    end

    it 'gives the new user their own invite code, which then works for others' do
      post '/users', params: { user: form }
      carol = User.find_by!(email: 'carol@example.com')
      get '/logout'
      post '/users', params: { user: form.merge(name: 'dave', email: 'dave@example.com', joinedwithcode: carol.code) }
      expect(User.find_by(email: 'dave@example.com')&.generation).to eq carol.generation + 1
    end

    it 'refuses an invite code nobody has' do
      post '/users', params: { user: form.merge(joinedwithcode: 'nonsense') }
      expect(User.find_by(email: 'carol@example.com')).to be_nil
      expect(response.body).to include('nonsense is not valid')
    end

    it 'refuses a duplicate email' do
      post '/users', params: { user: form.merge(email: inviter.email) }
      expect(User.where(email: inviter.email).count).to eq 1
    end

    it 'prefills the invite code from /join?code=' do
      get '/join', params: { code: 'inviteme' }
      expect(response.body).to include('value="inviteme"')
    end
  end

  describe 'editing your profile (PUT /users/:id)' do
    let(:user) { create(:user, password: password, password_confirmation: password, name: 'before') }

    before { sign_in user }

    # the settings page always sends every checkbox (check_box adds a hidden "0")
    let(:all_settings_off) do
      { follow_topic_on_created: '0', follow_topic_on_contributed: '0',
        follow_map_on_created: '0', follow_map_on_contributed: '0' }
    end

    def update(user_fields, extra = {})
      put "/users/#{user.id}", params: { user: { password: '', password_confirmation: '' }.merge(user_fields),
                                         settings: all_settings_off }.merge(extra)
    end

    it 'updates name and email without a password and goes home' do
      update(name: 'after', email: 'after@example.com')
      expect(response).to redirect_to(root_url)
      expect(user.reload).to have_attributes(name: 'after', email: 'after@example.com')
    end

    it 'saves the follow settings as the form sends them ("1"/"0")' do
      update({ name: 'after' }, settings: { follow_topic_on_created: '1', follow_topic_on_contributed: '0',
                                            follow_map_on_created: '1', follow_map_on_contributed: '1' })
      settings = user.reload.settings
      expect(settings.follow_topic_on_created).to eq '1'
      expect(settings.follow_topic_on_contributed).to eq '0'
      expect(settings.follow_map_on_contributed).to eq '1'
    end

    it 'turns emails off' do
      update(emails_allowed: '0')
      expect(user.reload.emails_allowed).to be false
    end

    it 'changes the password when the current password is right' do
      update({ password: 'a new password', password_confirmation: 'a new password' }, current_password: password)
      expect(response).to redirect_to(root_url)
      expect(user.reload.valid_password?('a new password')).to be true
    end

    it 'keeps the old password when the current password is wrong' do
      update({ password: 'a new password', password_confirmation: 'a new password' }, current_password: 'wrong')
      expect(response).to redirect_to(edit_user_path(user))
      expect(flash[:notice]).to eq 'Incorrect current password'
      expect(user.reload.valid_password?(password)).to be true
    end

    it 'stays signed in after changing the password' do
      update({ password: 'a new password', password_confirmation: 'a new password' }, current_password: password)
      get '/'
      expect(response.body).to include("Metamaps.ServerData.ActiveMapper = {\"id\":#{user.id}")
    end

    it 'answers a request without the settings fields with a 500 (current behaviour)' do
      put "/users/#{user.id}", params: { user: { name: 'after', password: '', password_confirmation: '' } }
      expect(response).to have_http_status(:internal_server_error)
    end

    it 'only ever edits the signed-in user, whatever id is in the URL' do
      other = create(:user, name: 'other')
      put "/users/#{other.id}", params: { user: { name: 'hijacked', password: '', password_confirmation: '' },
                                          settings: all_settings_off }
      expect(other.reload.name).to eq 'other'
      expect(user.reload.name).to eq 'hijacked'
    end
  end

  describe 'resetting a password (POST /users/password)' do
    it 'emails reset instructions' do
      expect do
        post '/users/password', params: { user: { email: inviter.email } }
      end.to change(ActionMailer::Base.deliveries, :count).by(1)
      expect(ActionMailer::Base.deliveries.last.to).to eq [inviter.email]
    end
  end

  describe 'GET /users/:id.json and /users/:id/details.json' do
    let(:viewer) { create(:user) }
    let!(:admin) { create(:user, admin: true) }

    context 'logged out' do
      it 'refuses both, so the user list can\'t be enumerated' do
        get "/users/#{inviter.id}.json"
        expect(response).to have_http_status(:unauthorized)
        get "/users/#{inviter.id}/details.json"
        expect(response).to have_http_status(:unauthorized)
        expect(response.body).not_to include(inviter.name)
      end

      it 'finds nobody through the mapper search' do
        get '/search/mappers', params: { term: inviter.name[0..2] }
        expect(JSON.parse(response.body)).to eq []
      end
    end

    context 'signed in' do
      before { sign_in viewer }

      it 'returns id, name and image, but not whether they are an admin' do
        get "/users/#{admin.id}.json"
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body).keys).to match_array %w[id name image]
      end

      it 'never includes the email or invite code' do
        get "/users/#{inviter.id}.json"
        expect(response.body).not_to include(inviter.email, inviter.code)
      end

      it 'returns profile details' do
        get "/users/#{inviter.id}/details.json"
        expect(response).to have_http_status(:ok)
        inviter.reload
        expect(JSON.parse(response.body)).to include('name' => inviter.name, 'generation' => inviter.generation)
      end

      it 'still tells you about your own admin flag on every page' do
        sign_in admin
        get '/'
        expect(response.body).to match(/Metamaps\.ServerData\.ActiveMapper = \{[^\n]*"admin":true/)
      end
    end
  end
end
