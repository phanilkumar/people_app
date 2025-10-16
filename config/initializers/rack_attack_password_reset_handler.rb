# frozen_string_literal: true

# Custom middleware to handle Rack Attack responses for password reset requests
# This ensures users get proper feedback when rate limits are hit
require_relative "rack_attack_handler_base"

class RackAttackPasswordResetHandler < RackAttackHandlerBase
  protected

  def should_handle?(env)
    request = Rack::Request.new(env)
    request.post? && request.path == "/users/password"
  end

  def redirect_path
    "/users/password/new"
  end

  def error_message_prefix
    "Too many password reset attempts."
  end
end

# Insert the middleware after Rack::Attack but before the main application
Rails.application.config.middleware.insert_after Rack::Attack, RackAttackPasswordResetHandler
