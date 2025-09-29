# frozen_string_literal: true

# Subscribe to Rack::Attack notifications to log blocked/throttled requests.
# This helps detect suspicious behavior and investigate incidents.

if ENV['RACK_ATTACK_EXTERNAL_NOTIFICATIONS'] == '1'
  ActiveSupport::Notifications.subscribe('rack.attack') do |_name, start, finish, _id, payload|
    req = payload[:request]
    match_type = payload[:match_type]
    discriminator = payload[:match_discriminator]
    matched = payload[:matched]
    throttle_data = payload[:match_data] || {}

    next unless %w[blocklist throttle].include?(match_type)

    log_payload = {
      event: 'rack.attack',
      match_type: match_type,
      matched: matched,
      discriminator: discriminator,
      ip: req.ip,
      method: req.request_method,
      path: req.path,
      user_agent: req.user_agent,
      throttle: throttle_data,
      duration_ms: ((finish - start) * 1000.0).round(2),
    }

    Rails.logger.warn("Rack::Attack: #{match_type} ip=#{req.ip} path=#{req.path} matched=#{matched} discriminator=#{discriminator} data=#{throttle_data}")

    # If you have Slack or error tracker integration, you could forward selectively here.
    # Example (pseudo): SecurityAlerts.notify(:rack_attack, log_payload) if match_type == 'blocklist'
  end
end


