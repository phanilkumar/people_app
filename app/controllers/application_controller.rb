class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Devise configuration
  before_action :configure_permitted_parameters, if: :devise_controller?

  protected

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up, keys: [ :name, :phone_number, :provider, :uid ])
    devise_parameter_sanitizer.permit(:account_update, keys: [ :name, :phone_number, :current_password ])
  end

  # Redirect to index page after sign out (including account cancellation)
  def after_sign_out_path_for(resource_or_scope)
    root_path
  end

  # Clear any stashed OAuth data after sign in
  def after_sign_in_path_for(resource)
    session.delete("devise.oauth_data")
    super
  end
end
