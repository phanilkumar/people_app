# frozen_string_literal: true

# Base class for Rack Attack handlers that provides common functionality
# for handling rate limiting responses and redirecting users with flash messages
class RackAttackHandlerBase
  def initialize(app)
    @app = app
  end

  def call(env)
    status, headers, response = @app.call(env)

    if status == 429 && should_handle?(env)
      handle_rate_limit(env, headers, response)
    else
      [ status, headers, response ]
    end
  rescue => e
    Rails.logger.error "[#{self.class.name}] Error: #{e.message}"
    [ status, headers, response ]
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
    retry_after = extract_retry_after(headers, response) || 300
    set_flash_message(env, retry_after)
    close_response_body(response)

    [ 302, redirect_headers(env, retry_after), [] ]
  end

  def extract_retry_after(headers, response)
    return unless headers["Content-Type"].to_s.include?("application/json")
    return unless response.respond_to?(:each)

    body = read_body(response)
    data = JSON.parse(body) if body && !body.empty?
    data["retry_after"] if data.is_a?(Hash)
  rescue JSON::ParserError => e
    Rails.logger.error "[#{self.class.name}] JSON parse error: #{e.message}"
    nil
  end

  def read_body(response)
    body_parts = []
    response.each { |part| body_parts << part }
    body_parts.join
  end

  def close_response_body(response)
    response.close if response.respond_to?(:close)
  end

  def set_flash_message(env, retry_after)
    unless env["rack.session"]
      Rails.logger.warn "[#{self.class.name}] Session not available"
      return
    end

    minutes = (retry_after / 60.0).ceil
    time_text = minutes == 1 ? "1 minute" : "#{minutes} minutes"
    message = "#{error_message_prefix} Please try again in #{time_text}."

    env["rack.session"]["flash"] = {
      "flashes" => { "alert" => message },
      "discard" => []
    }
  end

  def redirect_headers(env, retry_after)
    {
      "Location" => redirect_path,
      "Content-Type" => "text/html",
      "Content-Length" => "0",
      "X-Rate-Limited-By" => env["rack.attack.matched"].to_s,
      "Retry-After" => retry_after.to_s
    }
  end
end
