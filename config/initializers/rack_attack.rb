# frozen_string_literal: true

class Rack::Attack
  self.cache.store = Rails.cache

  # ----------------------------
  # Global Request Throttling
  # ----------------------------
  throttle('req/ip', limit: 300, period: 5.minutes, &:ip)

  # ----------------------------
  # Login Attempt Throttling
  # ----------------------------
  throttle('logins/ip', limit: 20, period: 1.minute) do |req|
    req.ip if req.post? && req.path =~ /sign_in|login/
  end

  throttle('logins/ip+account', limit: 10, period: 1.minute) do |req|
    if req.post? && req.path =~ /sign_in|login/
      login = req.params['email'] || req.params.dig('user', 'email')
      "#{req.ip}:#{login.to_s.downcase}" if login.present?
    end
  end

  # ----------------------------
  # Adaptive failed login throttle (short burst, IP+account)
  # ----------------------------
  # throttle('failed-logins/ip+account', limit: 5, period: 20.seconds) do |req|
  #   if req.post? && req.path =~ /sign_in|login/
  #     login = req.params['email'] || req.params.dig('user', 'email')
  #     if login.present?
  #       key = "failed_login:#{req.ip}:#{login.to_s.downcase}"
  #       # Always throttle this IP+account combination if there are recent failures
  #       if Rails.cache.read(key).to_i > 0
  #         "#{req.ip}:#{login.to_s.downcase}"
  #       end
  #     end
  #   end
  # end


# ----------------------------
# Fail2Ban style blocking
# ----------------------------
# Rack::Attack.blocklist('fail2ban/login') do |req|
#   if req.post? && req.path =~ /sign_in|login/
#     login = req.params['email'] || req.params.dig('user', 'email')
#     if login.present?
#       key = "failed_login:#{req.ip}:#{login.to_s.downcase}"
#       failures = Rails.cache.read(key).to_i
      
#       # Block if there are 5 or more recent failures
#       failures >= 5
#     end
#   end
# end
#-----------------

Rack::Attack.blocklist('fail2ban/login') do |req|
  if req.post? && req.path =~ /sign_in|login/
    login = req.params['email'] || req.params.dig('user', 'email')
    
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
        req.env['rack.attack.retry_after'] = retry_after
        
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
  throttle('password_resets/ip', limit: 5, period: 1.hour) do |req|
    req.ip if req.post? && req.path =~ /password|reset/
  end

  # ----------------------------
  # Responses
  # ----------------------------
  self.throttled_responder = lambda do |request|
    match_data  = request.env['rack.attack.match_data'] || {}
    retry_after = (match_data[:period] || 60).to_i
    [
      429,
      { 'Content-Type' => 'application/json',
        'Retry-After' => retry_after.to_s },
      [{ error: 'Too Many Requests',
         message: 'Rate limit exceeded. Please try again later.' }.to_json]
    ]
  end


end
