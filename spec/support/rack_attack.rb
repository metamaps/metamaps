# frozen_string_literal: true

# Throttle counters live in a MemoryStore that lasts the whole run, so start
# each example from zero; otherwise enough logins in a row would get a 429.
RSpec.configure do |config|
  config.before { Rack::Attack.reset! }
end
