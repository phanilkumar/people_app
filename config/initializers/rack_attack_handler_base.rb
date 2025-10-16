# frozen_string_literal: true
# config/initializers/rack_attack_handler_base.rb

# Base class for Rack Attack handlers that provides common functionality
# for handling rate limiting responses and redirecting users with flash messages
class RackAttackHandlerBase
  def initialize(app)
    @app = app
  end

  def call(env)
    # Validate input
    unless env.is_a?(Hash)
      Rails.logger.error "[#{self.class.name}] Invalid env parameter - not a Hash: #{env.class}"
      return safe_error_response
    end

    status, headers, response = @app.call(env)

    if status == 429 && should_handle?(env)
      handle_rate_limit(env, headers, response)
    else
      [status, headers, response]
    end
  rescue => e
    Rails.logger.error "[#{self.class.name}] Error in call: #{e.message}"
    Rails.logger.error "[#{self.class.name}] Backtrace: #{e.backtrace.first(5).join("\n")}"
    safe_error_response
  end

  protected

  def should_handle?(env)
    raise NotImplementedError, "Subclasses must implement should_handle?"
  end

  def redirect_path
    raise NotImplementedError, "Subclasses must implement redirect_path"
  end

  def error_message_prefix
    raise NotImplementedError, "Subclasses must implement error_message_prefix"
  end

  private

  def handle_rate_limit(env, headers, response)
    Rails.logger.info "[#{self.class.name}] Handling rate limit for #{env['PATH_INFO']}"
    
    retry_after = extract_retry_after(headers, response) || 300
    Rails.logger.info "[#{self.class.name}] Retry after: #{retry_after}s"
    
    set_flash_message(env, retry_after)
    close_response_body(response)

    redirect_headers_hash = redirect_headers(env, retry_after)
    [302, redirect_headers_hash, []]
  rescue => e
    Rails.logger.error "[#{self.class.name}] Error handling rate limit: #{e.message}"
    # Return a safe redirect even if flash setting failed
    [302, { "Location" => redirect_path, "Content-Type" => "text/html" }, []]
  end

  def extract_retry_after(headers, response)
    # Validate headers is a Hash
    return nil unless headers.is_a?(Hash)
    return nil unless headers["Content-Type"].to_s.include?("application/json")
    return nil unless response.respond_to?(:each)

    body = read_body(response)
    return nil if body.nil? || body.empty?

    data = JSON.parse(body)
    data["retry_after"] if data.is_a?(Hash)
  rescue JSON::ParserError => e
    Rails.logger.error "[#{self.class.name}] JSON parse error: #{e.message}"
    nil
  rescue => e
    Rails.logger.error "[#{self.class.name}] Error extracting retry_after: #{e.message}"
    nil
  end

  def read_body(response)
    body_parts = []
    response.each { |part| body_parts << part }
    body_parts.join
  rescue => e
    Rails.logger.error "[#{self.class.name}] Error reading response body: #{e.message}"
    ""
  end

  def close_response_body(response)
    response.close if response.respond_to?(:close)
  rescue => e
    Rails.logger.error "[#{self.class.name}] Error closing response: #{e.message}"
  end

  def set_flash_message(env, retry_after)
    # Validate env is a Hash
    unless env.is_a?(Hash)
      Rails.logger.warn "[#{self.class.name}] Cannot set flash - env is not a Hash: #{env.class}"
      return
    end

    # Get and validate session
    session = env["rack.session"]
    unless session.is_a?(Hash)
      Rails.logger.warn "[#{self.class.name}] Cannot set flash - session not available or not a Hash: #{session.class}"
      return
    end

    # Build flash message
    minutes = (retry_after / 60.0).ceil
    time_text = minutes == 1 ? "1 minute" : "#{minutes} minutes"
    message = "#{error_message_prefix} Please try again in #{time_text}."

    # Set flash in session
    session["flash"] = {
      "flashes" => { "alert" => message },
      "discard" => []
    }

    Rails.logger.info "[#{self.class.name}] Flash message set: #{message}"
  rescue => e
    Rails.logger.error "[#{self.class.name}] Error setting flash message: #{e.message}"
    Rails.logger.error "[#{self.class.name}] Backtrace: #{e.backtrace.first(3).join("\n")}"
  end

  def redirect_headers(env, retry_after)
    headers = {
      "Location" => redirect_path,
      "Content-Type" => "text/html",
      "Content-Length" => "0",
      "Retry-After" => retry_after.to_s
    }

    # Safely add X-Rate-Limited-By header if available
    if env.is_a?(Hash) && env["rack.attack.matched"]
      headers["X-Rate-Limited-By"] = env["rack.attack.matched"].to_s
    end

    headers
  rescue => e
    Rails.logger.error "[#{self.class.name}] Error building redirect headers: #{e.message}"
    # Return minimal safe headers
    {
      "Location" => redirect_path,
      "Content-Type" => "text/html",
      "Content-Length" => "0"
    }
  end

  def safe_error_response
    [
      500,
      { "Content-Type" => "text/html", "Content-Length" => "0" },
      []
    ]
  end
end
