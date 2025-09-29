# frozen_string_literal: true

if defined?(Warden)
  # Clear failures on successful login
  Warden::Manager.after_authentication do |_user, auth, _opts|
    begin
      req = ActionDispatch::Request.new(auth.request.env)
      login = req.params['email'] || req.params.dig('user', 'email')
      if login.present?
        cache_key = "failed_login:#{req.ip}:#{login.to_s.downcase}"
        Rails.cache.delete(cache_key)
        Rails.logger.info("Rack Attack: Cleared failed login counter for #{cache_key}")
      end
    rescue => e
      Rails.logger.debug("Warden after_authentication error: #{e.class}: #{e.message}")
    end
  end

  # Increment failures on failed login
  Warden::Manager.before_failure do |env, _opts|
    begin
      req = ActionDispatch::Request.new(env)
      login = req.params['email'] || req.params.dig('user', 'email')
      if login.present?
        cache_key = "failed_login:#{req.ip}:#{login.to_s.downcase}"
        
        # Read current failures
        current_failures = Rails.cache.read(cache_key).to_i
        
        if current_failures == 0
          # First failure - set expiry for 5 minutes
          Rails.cache.write(cache_key, 1, expires_in: 5.minutes)
          Rails.logger.warn("Rack Attack: First failed login for #{cache_key}")
        else
          # Subsequent failures - increment WITHOUT changing expiry
          Rails.cache.increment(cache_key)
          Rails.logger.warn("Rack Attack: Failed login count=#{current_failures + 1} for #{cache_key}")
        end
      end
    rescue => e
      Rails.logger.debug("Warden before_failure error: #{e.class}: #{e.message}")
    end
  end
  
  # Extra guard: after_set_user
  Warden::Manager.after_set_user do |user, auth, _opts|
    begin
      if user.nil? && auth.winning_strategy && auth.winning_strategy.failure?
        req = ActionDispatch::Request.new(auth.request.env)
        login = req.params['email'] || req.params.dig('user', 'email')
        if login.present?
          cache_key = "failed_login:#{req.ip}:#{login.to_s.downcase}"
          
          current_failures = Rails.cache.read(cache_key).to_i
          
          if current_failures == 0
            Rails.cache.write(cache_key, 1, expires_in: 5.minutes)
          else
            Rails.cache.increment(cache_key)
          end
          
          Rails.logger.warn("Rack Attack: Failed login (after_set_user) for #{cache_key}")
        end
      end
    rescue => e
      Rails.logger.debug("Warden after_set_user error: #{e.class}: #{e.message}")
    end
  end
end
