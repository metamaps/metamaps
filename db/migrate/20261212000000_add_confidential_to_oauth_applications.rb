# frozen_string_literal: true

# Doorkeeper 5 checks whether an OAuth application can keep its secret.
# Existing applications stay confidential, Doorkeeper's default.
class AddConfidentialToOauthApplications < ActiveRecord::Migration[6.1]
  def change
    add_column :oauth_applications, :confidential, :boolean, null: false, default: true
  end
end
