# frozen_string_literal: true

class UserPolicy < ApplicationPolicy
  # profiles are only for signed-in users, so logged-out visitors can't list every account
  def index?
    user.present?
  end

  def show?
    user.present?
  end

  def create?
    raise 'Create should be handled by Devise'
  end

  def update?
    user == record
  end

  def destroy?
    false
  end

  def details?
    show?
  end

  def updatemetacodes?
    update?
  end

  def update_metacode_focus?
    update?
  end

  # API action
  def current?
    user == record
  end

  class Scope < Scope
    def resolve
      user.present? ? scope.all : scope.none
    end
  end
end
