# frozen_string_literal: true

# New users copy these metacodes into their settings (UserPreference) when created,
# and the logged-in layout assumes that list isn't empty. Create them before any
# user in specs that render full pages for a signed-in user.
module DefaultMetacodes
  NAMES = %w[Action Aim Idea Question Note Wildcard Subject].freeze

  def create_default_metacodes
    NAMES.map { |name| Metacode.find_by(name: name) || create(:metacode, name: name) }
  end
end

RSpec.configure do |config|
  config.include DefaultMetacodes
end
