# frozen_string_literal: true

# Custom middleware to handle Rack Attack responses for password reset requests
# This ensures users get proper feedback when rate limits are hit
class RackAttackPasswordResetHandler
  def initialize(app)
    @app = app
  end

  def call(env)
    status, headers, response = @app.call(env)

    # Check if this is a rate-limited password reset request
    if status == 429 && password_reset_request?(env)
      handle_password_reset_rate_limit(env, status, headers, response)
    else
      [status, headers, response]
    end
  end

  private

  def password_reset_request?(env)
    request = Rack::Request.new(env)
    request.post? && request.path == "/users/password"
  end

  def handle_password_reset_rate_limit(env, status, headers, response)
    request = Rack::Request.new(env)
    
    # Parse the response to get retry information
    body = response.respond_to?(:body) ? response.body.join : response.join
    data = JSON.parse(body) rescue {}
    retry_after = data["retry_after"] || 300

    # Convert seconds to human-readable format
    minutes = (retry_after / 60.0).ceil
    time_text = minutes == 1 ? "1 minute" : "#{minutes} minutes"

    # Create a proper HTML response with error message
    error_message = "Too many password reset attempts. Please try again in #{time_text}."
    
    # Store the error in session for flash message
    session = env["rack.session"] ||= {}
    session["flash"] = { 
      "flashes" => { "alert" => error_message }, 
      "discard" => [] 
    }

    # Redirect to password reset form with error
    redirect_headers = {
      "Location" => "/users/password/new",
      "Content-Type" => "text/html",
      "X-Rate-Limited-By" => env["rack.attack.matched"].to_s,
      "Retry-After" => retry_after.to_s
    }

    [302, redirect_headers, ["Redirecting..."]]
  end
end

# Insert the middleware after Rack::Attack but before the main application
Rails.application.config.middleware.insert_after Rack::Attack, RackAttackPasswordResetHandler
