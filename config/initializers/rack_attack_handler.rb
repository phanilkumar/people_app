# config/initializers/rack_attack_handler.rb
class RackAttackHandler
  def initialize(app)
    @app = app
  end

  def call(env)
    status, headers, response = @app.call(env)

    if status == 429 && env["rack.attack.matched"]
      # Parse response to get retry time
      body = response.respond_to?(:body) ? response.body.join : response.join
      data = JSON.parse(body) rescue {}
      retry_after = data["retry_after"] || 300

      # Convert seconds to minutes for display
      minutes = (retry_after / 60.0).ceil

      # Store flash message using ActionDispatch::Flash-compatible structure
      session = env["rack.session"] ||= {}
      message = "Too many failed login attempts. Please try again in #{minutes} minute."
      session["flash"] = { "flashes" => { "alert" => message }, "discard" => [] }

      headers = {
        "Location" => "/users/sign_in",
        "Content-Type" => "text/html",
        "X-Rate-Limited-By" => env["rack.attack.matched"].to_s
      }
      return [ 302, headers, [ "Redirecting..." ] ]
    end

    [ status, headers, response ]
  end
end

Rails.application.config.middleware.insert_after ActionDispatch::Flash, RackAttackHandler
