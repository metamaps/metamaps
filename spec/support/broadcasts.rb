# frozen_string_literal: true

# Records ActionCable broadcasts instead of sending them, so specs can check what
# realtime messages a change produces. Works the same on every Rails version
# (have_broadcasted_to needs the Rails 6 test adapter).
module BroadcastHelpers
  # returns an array that fills up with [stream, payload] pairs
  def capture_broadcasts
    sent = []
    allow(ActionCable.server).to receive(:broadcast) { |stream, payload| sent << [stream, payload] }
    sent
  end
end

RSpec.configure do |config|
  config.include BroadcastHelpers
end
