# frozen_string_literal: true

# config/initializers/rack_attack_handler.rb
require_relative 'rack_attack_handler_base'

class RackAttackHandler < RackAttackHandlerBase
  protected

  def should_handle?(env)
    env["rack.attack.matched"]
  end

  def redirect_path
    "/users/sign_in"
  end

  def error_message_prefix
    "Too many failed login attempts."
  end
end

Rails.application.config.middleware.insert_after ActionDispatch::Flash, RackAttackHandler
