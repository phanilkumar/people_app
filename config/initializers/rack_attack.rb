# frozen_string_literal: true

class Rack::Attack
  self.cache.store = Rails.cache

  # ----------------------------
  # Blocklists
  # ----------------------------

  # Block requests with no user agent (likely bots)
  blocklist("block_empty_user_agent") do |req|
    devise_paths = [ "/users/password", "/users/confirmation", "/users/sign_in", "/users" ]
    if devise_paths.include?(req.path) && req.post?
      is_blocked = req.user_agent.blank?

      if is_blocked
        Rails.logger.warn("[Rack::Attack] BLOCKED - Empty user agent - IP: #{req.ip}, Path: #{req.path}")
      end

      is_blocked
    end
  end

  # ----------------------------
  # Global Request Throttling
  # ----------------------------
  throttle("req/ip", limit: 300, period: 5.minutes, &:ip)

  # ----------------------------
  # Login Attempt Throttling
  # ----------------------------
  throttle("logins/ip", limit: 20, period: 1.minute) do |req|
    req.ip if req.post? && req.path =~ /sign_in|login/
  end

  throttle("logins/ip+account", limit: 10, period: 1.minute) do |req|
    if req.post? && req.path =~ /sign_in|login/
      login = req.params["email"] || req.params.dig("user", "email")
      "#{req.ip}:#{login.to_s.downcase}" if login.present?
    end
  end


# ----------------------------
# Fail2Ban style blocking
# ----------------------------

Rack::Attack.blocklist("fail2ban/login") do |req|
  if req.post? && req.path =~ /sign_in|login/
    login = req.params["email"] || req.params.dig("user", "email")

    if login.present?
      key = "failed_login:#{req.ip}:#{login.to_s.downcase}"
      failures = Rails.cache.read(key).to_i

      Rails.logger.info("[Rack::Attack] Login attempt - IP: #{req.ip}, Email: #{login}, Failures: #{failures}")

      if failures >= 5
        # Get the TTL of the failure key to tell user how long to wait
        ttl = if Rails.cache.respond_to?(:redis)
                Rails.cache.redis.ttl(key)
        else
                60 # default
        end

        retry_after = ttl > 0 ? ttl : 60
        req.env["rack.attack.retry_after"] = retry_after

        Rails.logger.error("[Rack::Attack] BLOCKED - Too many failures - IP: #{req.ip}, Email: #{login}, Failures: #{failures}, Retry in: #{retry_after}s")
        true # Block completely
      else
        Rails.logger.debug("[Rack::Attack] Login allowed - IP: #{req.ip}, Email: #{login}, Failures: #{failures}")
        false
      end
    end
  end
end

  # ----------------------------
  # Password Reset Throttling
  # ----------------------------
  throttle("password_reset/ip", limit: 5, period: 1.hour) do |req|
    req.ip if req.post? && req.path =~ /password|reset/
  end

  # Throttle password reset requests by email
  throttle("password_reset/email", limit: 5, period: 1.hour) do |req|
    if req.path == "/users/password" && req.post?
      req.params.dig("user", "email")&.to_s&.downcase&.presence
    end
  end

  # ----------------------------
  # Email Confirmation Throttling
  # ----------------------------

  # Throttle confirmation resend by email
  throttle("confirmation/email", limit: 5, period: 1.hour) do |req|
    if req.path == "/users/confirmation" && req.post?
      req.params.dig("user", "email")&.to_s&.downcase&.presence
    end
  end

  # ----------------------------
  # Confirmation Throttling
  # ----------------------------

  # Throttle confirmation resend by IP
  throttle("confirmation/ip", limit: 5, period: 1.hour) do |req|
    if req.path == "/users/confirmation" && req.post?
      req.ip
    end
  end

  # ----------------------------
  # Unlock Throttling
  # ----------------------------

  # Throttle unlock resend by IP
  throttle("unlock/ip", limit: 5, period: 1.hour) do |req|
    if req.path == "/users/unlock" && req.post?
      req.ip
    end
  end

  # Throttle unlock resend by email
  throttle("unlock/email", limit: 5, period: 1.hour) do |req|
    if req.path == "/users/unlock" && req.post?
      req.params.dig("user", "email")&.to_s&.downcase&.presence
    end
  end

  # ----------------------------
  # OTP Resend Throttling
  # ----------------------------

  # Throttle OTP resend by IP (prevents single IP from spamming)
  throttle("otp_resend/ip",
    limit: ENV.fetch("RACK_ATTACK_OTP_RESEND_IP_LIMIT", 10).to_i,
    period: ENV.fetch("RACK_ATTACK_OTP_RESEND_IP_PERIOD", 3600).to_i.seconds
  ) do |req|
    if req.path == "/resend_phone_otp" && req.post?
      req.ip
    end
  end

  # Throttle OTP resend by phone number (prevents targeting specific users)
  throttle("otp_resend/phone",
    limit: ENV.fetch("RACK_ATTACK_OTP_RESEND_PHONE_LIMIT", 5).to_i,
    period: ENV.fetch("RACK_ATTACK_OTP_RESEND_PHONE_PERIOD", 3600).to_i.seconds
  ) do |req|
    if req.path == "/resend_phone_otp" && req.post?
      # Get the phone number from the pending user session
      user_id = req.session[:pending_phone_user_id]
      if user_id
        user = User.find_by(id: user_id)
        user&.phone_number&.downcase&.presence
      end
    end
  end

  # Throttle OTP resend with short cooldown (prevents rapid-fire requests)
  throttle("otp_resend/cooldown",
    limit: 1,
    period: ENV.fetch("RACK_ATTACK_OTP_RESEND_COOLDOWN", 30).to_i.seconds
  ) do |req|
    if req.path == "/resend_phone_otp" && req.post?
      # Use a combination of IP and session ID for per-user cooldown
      session_id = req.session.id rescue nil
      "#{req.ip}:#{session_id}" if session_id
    end
  end

  # ----------------------------
  # Responses
  # ----------------------------
  self.throttled_responder = lambda do |request|
    match_data  = request.env["rack.attack.match_data"] || {}
    retry_after = (match_data[:period] || 60).to_i
    [
      429,
      { "Content-Type" => "application/json",
        "Retry-After" => retry_after.to_s },
      [ { error: "Too Many Requests",
         message: "Rate limit exceeded. Please try again later." }.to_json ]
    ]
  end

  # Response for blocklisted requests (fail2ban)
  self.blocklisted_responder = lambda do |request|
    retry_after = request.env["rack.attack.retry_after"] || 300

    [
      429,
      {
        "Content-Type" => "application/json",
        "Retry-After" => retry_after.to_s
      },
      [ {
        error: "Account Temporarily Locked",
        message: "Too many failed login attempts. Please try again later.",
        retry_after: retry_after,
        blocked: true
      }.to_json ]
    ]
  end
end
