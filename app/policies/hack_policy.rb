# frozen_string_literal: true

class HackPolicy < ApplicationPolicy
  # the server fetches whatever URL it's given, so only for signed-in users
  def load_url_title?
    user.present?
  end
end
