# frozen_string_literal: true

require_relative 'boot'

require 'csv'
# rails/all minus Active Storage, Action Mailbox and Action Text (files use paperclip)
require 'rails'
require 'active_model/railtie'
require 'active_job/railtie'
require 'active_record/railtie'
require 'action_controller/railtie'
require 'action_mailer/railtie'
require 'action_view/railtie'
require 'action_cable/engine'
require 'sprockets/railtie'
require 'rails/test_unit/railtie'

Bundler.require(*Rails.groups)

module Metamaps
  class Application < Rails::Application
    # Settings in config/environments/* take precedence over those specified here.
    # Application configuration should go into files in config/initializers
    # -- all .rb files in that directory are automatically loaded.
    #
    config.autoloader = :zeitwerk

    config.active_job.queue_adapter = if ENV['ACTIVE_JOB_FRAMEWORK'] == 'sucker_punch'
                                        :sucker_punch
                                      else
                                        :delayed_job
                                      end

    # the 6.1 default; DeliveryJob is removed in 6.1. Already-queued DeliveryJob jobs still run on 6.0
    config.action_mailer.delivery_job = 'ActionMailer::MailDeliveryJob'

    # users.settings is a YAML-serialized UserPreference; Rails 5.2.8.1+ only loads permitted classes
    config.active_record.yaml_column_permitted_classes = ['UserPreference']

    # 6.1's cache format goes away in 7.2. Rails.cache isn't used directly, and 7.1 reads older entries
    config.active_support.cache_format_version = 7.1

    # to_time keeps the receiver's timezone; the only behaviour in Rails 8.1
    config.active_support.to_time_preserves_timezone = :zone

    # Custom directories with classes and modules you want to be autoloadable.
    config.autoload_paths << Rails.root.join('app', 'decorators', 'services')

    # Configure the default encoding used in templates for Ruby 1.9.
    config.encoding = 'utf-8'

    config.to_prepare do
      Doorkeeper::ApplicationsController.layout 'application'
      Doorkeeper::AuthorizationsController.layout 'application'
      Doorkeeper::AuthorizedApplicationsController.layout 'application'
      Doorkeeper::ApplicationController.helper ApplicationHelper
    end

    # Configure sensitive parameters which will be filtered from the log file.
    config.filter_parameters += [:password]

    # Enable the asset pipeline
    config.assets.initialize_on_precompile = false

    # Version of your assets, change this if you want to expire all your assets
    config.assets.version = '2.0'

    config.generators do |g|
      g.test_framework :rspec
    end

    # pundit errors return 403 FORBIDDEN
    config.action_dispatch.rescue_responses['Pundit::NotAuthorizedError'] = :forbidden

    # S3 file storage
    config.paperclip_defaults = {
      storage: :s3,
      s3_protocol: 'https',
      s3_region: ENV['S3_REGION'],
      s3_credentials: {
        bucket: ENV['S3_BUCKET_NAME'],
        access_key_id: ENV['AWS_ACCESS_KEY_ID'],
        secret_access_key: ENV['AWS_SECRET_ACCESS_KEY']
      }
    }
  end
end
