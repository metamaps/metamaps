# frozen_string_literal: true

# Set up gems listed in the Gemfile.
ENV['BUNDLE_GEMFILE'] ||= File.expand_path('../Gemfile', __dir__)

require 'bundler/setup'
# Rails 6.1's ActiveSupport uses Logger without requiring it, which breaks
# with concurrent-ruby >= 1.3.5. Fixed in Rails 7.1; remove then.
require 'logger'
