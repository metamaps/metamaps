# frozen_string_literal: true

require 'rails_helper'
require 'rake'

# Every email the app sends, triggered by the real actions (not by calling mailers
# directly), including whether the "allow emails" setting stops it (issue draft 09).
# lives in spec/services, not spec/mailers: mailer specs swap ActiveJob to its test adapter,
# and the digest needs deliver_later to go through delayed_job like production
RSpec.describe 'notification emails' do
  let!(:default_metacodes) { create_default_metacodes }
  let(:owner) { create(:user, name: 'owner') }
  let(:requester) { create(:user, name: 'requester') }
  let(:follower) { create(:user, name: 'follower') }
  let(:map) { create(:map, user: owner, permission: 'private', name: 'Secret plans') }

  before do
    allow(ActionCable.server).to receive(:broadcast)
    ActionMailer::Base.deliveries.clear
  end

  def emails_to(user)
    ActionMailer::Base.deliveries.select { |mail| mail.to.include?(user.email) }
  end

  describe 'access requests (transactional)' do
    it 'emails the map owner when someone requests access' do
      AccessRequest.create!(user: requester, map: map)
      run_jobs
      mail = emails_to(owner).last
      expect(mail.subject).to include('Secret plans')
      expect(mail.body.encoded).to include('requester', "/maps/#{map.id}/approve_access/")
    end

    it 'emails the requester when the owner approves' do
      request = AccessRequest.create!(user: requester, map: map)
      run_jobs
      request.approve
      run_jobs
      expect(emails_to(requester).map(&:subject).join).to include('Secret plans')
    end

    it 'emails someone the owner adds as a collaborator' do
      map.add_new_collaborators([requester.id])
      run_jobs
      expect(emails_to(requester).map(&:subject).join).to include('Secret plans')
    end

    # draft 09 step 1: what happens today when the owner has turned emails off?
    it 'does not email an owner who turned emails off (in-app notification only)' do
      owner.update!(emails_allowed: false)
      AccessRequest.create!(user: requester, map: map)
      run_jobs
      expect(emails_to(owner)).to be_empty
      expect(Mailboxer::Receipt.where(receiver_id: owner.id).count).to eq 1
    end
  end

  describe 'activity on things you follow' do
    let(:public_map) { create(:map, user: owner, permission: 'public', name: 'Open map') }
    let(:topic) { create(:topic, user: owner, permission: 'public', name: 'Solar panels') }

    before { FollowService.follow(topic, follower, 'followed') }

    it 'emails followers when the topic is added to a map' do
      create(:mapping, map: public_map, mappable: topic, user: owner)
      run_jobs
      mail = emails_to(follower).last
      expect(mail.subject).to include('Solar panels')
      expect(mail.body.encoded).to include('Open map')
    end

    it 'emails followers when the topic is connected to another' do
      other = create(:topic, user: owner, permission: 'public', name: 'Grid storage')
      create(:synapse, user: owner, permission: 'public', topic1: topic, topic2: other)
      run_jobs
      expect(emails_to(follower).last.subject).to include('Solar panels')
    end

    it 'does not email followers who turned emails off' do
      follower.update!(emails_allowed: false)
      create(:mapping, map: public_map, mappable: topic, user: owner)
      run_jobs
      expect(emails_to(follower)).to be_empty
    end

    it 'does not email the person who made the change' do
      FollowService.follow(topic, owner, 'followed')
      create(:mapping, map: public_map, mappable: topic, user: owner)
      run_jobs
      expect(emails_to(owner)).to be_empty
    end
  end

  describe 'daily digest (rake metamaps:deliver_map_activity_emails)' do
    let(:public_map) { create(:map, user: owner, permission: 'public', name: 'Busy map') }

    before do
      Rails.application.load_tasks unless Rake::Task.task_defined?('metamaps:deliver_map_activity_emails')
      Rake::Task['metamaps:deliver_map_activity_emails'].reenable
      FollowService.follow(public_map, follower, 'followed')
      Timecop.travel(2.hours.ago) do
        create(:mapping, map: public_map, mappable: create(:topic, user: owner, permission: 'public'), user: owner)
      end
      run_jobs
      ActionMailer::Base.deliveries.clear
    end

    it 'emails followers a summary of the last day on maps they follow' do
      Rake::Task['metamaps:deliver_map_activity_emails'].invoke
      run_jobs # the task uses deliver_later
      mail = emails_to(follower).last
      expect(mail).to be_present
      expect(mail.subject).to include('Busy map')
    end

    it 'skips followers who turned emails off' do
      follower.update!(emails_allowed: false)
      Rake::Task['metamaps:deliver_map_activity_emails'].invoke
      run_jobs
      expect(emails_to(follower)).to be_empty
    end
  end
end
