module Admin
  class BaseController < ApplicationController
    layout "admin"

    check_authorization

    rescue_from CanCan::AccessDenied do |exception|
      redirect_to admin_root_path, alert: exception.message
    end

    private

    # Authentication#require_authentication runs before this, so the session is resumed.
    def current_ability = @current_ability ||= Ability.new(current_user)
  end
end
