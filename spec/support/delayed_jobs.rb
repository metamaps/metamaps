# frozen_string_literal: true

# handle_asynchronously callbacks only queue a job in tests, as in production.
# run_jobs works them off the same way the production worker does (the record
# is serialized and reloaded), so specs see what really happens in the worker.
module DelayedJobHelpers
  def run_jobs
    Delayed::Worker.new(quiet: true).work_off
  end
end

RSpec.configure do |config|
  config.include DelayedJobHelpers
end
