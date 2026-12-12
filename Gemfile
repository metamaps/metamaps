# frozen_string_literal: true

source 'https://rubygems.org'
ruby '2.6.10'

gem 'rails', '~> 6.0.6'

# transitive; newer ffi needs ruby 3. remove once we're on ruby 3
gem 'ffi', '~> 1.15.5'
# transitive; 1.14+ needs ruby 2.7. remove once we're on ruby 2.7
gem 'nokogiri', '~> 1.13.10'

gem 'active_model_serializers'
gem 'aws-sdk', '~> 2.7.0'
gem 'delayed_job', '~> 4.1.5' # 4.2 needs rails 7.2; unpin when we get there
gem 'delayed_job_active_record'
gem 'devise', '~> 4.7'
gem 'doorkeeper'
gem 'dotenv-rails'
gem 'exception_notification'
gem 'httparty'
gem 'json'
gem 'kaminari'
gem 'mailboxer'
gem 'paperclip'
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
gem 'uglifier'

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
  gem 'tunemygc'
end
