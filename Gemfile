# frozen_string_literal: true

source 'https://rubygems.org'
ruby '3.4.13'

gem 'rails', '~> 7.0.8'

# no longer default gems as of ruby 3.4 (benchmark and ostruct: ruby 4)
gem 'base64'
gem 'benchmark'
gem 'bigdecimal'
gem 'csv'
gem 'drb'
gem 'mutex_m'
gem 'observer'
gem 'ostruct'

gem 'active_model_serializers'
gem 'aws-sdk-s3' # paperclip's S3 storage
gem 'delayed_job', '~> 4.1.5' # 4.2 needs rails 7.2; unpin when we get there
gem 'delayed_job_active_record'
gem 'devise', '~> 4.7'
gem 'doorkeeper', '~> 5.8'
gem 'dotenv-rails'
gem 'exception_notification'
gem 'httparty'
gem 'json'
gem 'kaminari'
gem 'mailboxer'
gem 'kt-paperclip' # maintained fork of paperclip, which stopped at Ruby 2
gem 'pg'
gem 'puma'
gem 'pundit'
gem 'pundit_extra'
gem 'rack-attack'
gem 'rack-cors'
gem 'redis', '~> 3.3.3'
gem 'slack-notifier'
gem 'snorlax'
gem 'sucker_punch'

# asset stuff
gem 'jquery-rails'
gem 'jquery-ui-rails'
gem 'sass-rails'
gem 'sprockets', '~> 3.7' # 4 needs app/assets/config/manifest.js; separate change
gem 'terser' # uglifier can't parse the ES6 in Rails 7's action_cable.js

group :test do
  gem 'brakeman', require: false
  gem 'factory_bot_rails'
  gem 'json-schema'
  gem 'rspec-rails'
  gem 'shoulda-matchers'
  gem 'simplecov', require: false
end

group :development, :test do
  gem 'better_errors'
  gem 'binding_of_caller'
  gem 'faker'
  gem 'pry-byebug'
  gem 'pry-rails'
  gem 'rubocop', '~> 0.48.1' # match code climate https://github.com/tootsuite/mastodon/issues/1758
  gem 'timecop'
end
