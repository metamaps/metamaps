# frozen_string_literal: true

require 'rails_helper'

# Tests run with eager_load off, so a file under app/ that doesn't load (bad
# constant name, syntax error, missing dependency) only fails in production,
# where eager_load is on. Load everything here to catch that early; it also
# flags naming problems before the move to Zeitwerk (Rails 7).
RSpec.describe 'eager loading' do
  it 'loads every file in the app without errors' do
    expect { Rails.application.eager_load! }.not_to raise_error
  end
end
