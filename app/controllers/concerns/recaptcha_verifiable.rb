# frozen_string_literal: true

module RecaptchaVerifiable
    extend ActiveSupport::Concern

    private

    def verify_recaptcha_or_skip!(model: nil, action: nil, minimum_score: nil)
      return true unless recaptcha_enabled?
      
      # For v2 checkbox, we don't need action or minimum_score parameters
      # Just verify the response token
      result = verify_recaptcha(model: model)

      # Enhanced logging for debugging
      Rails.logger.info("reCAPTCHA verification attempt: result=#{result}, action=#{action}")
      
      log_recaptcha_failure(action) unless result

      result
    end

    def recaptcha_enabled?
      @recaptcha_enabled ||= recaptcha_keys_present?
    end

    def recaptcha_keys_present?
      site_key = recaptcha_site_key
      secret_key = recaptcha_secret_key
      site_key.present? && secret_key.present?
    end

    def recaptcha_site_key
      ENV["RECAPTCHA_SITE_KEY"] ||
        Rails.application.credentials.dig(:recaptcha, :site_key)
    end

    def recaptcha_secret_key
      ENV["RECAPTCHA_SECRET_KEY"] ||
        Rails.application.credentials.dig(:recaptcha, :secret_key)
    end

    def default_minimum_score
      ENV.fetch("RECAPTCHA_MINIMUM_SCORE", "0.5").to_f
    end

    def log_recaptcha_failure(action)
    reply = respond_to?(:recaptcha_reply) ? recaptcha_reply : nil
    parsed_error_codes = nil
    raw_error_codes = nil
    hostname = nil
    score = nil
    action_name = nil

    if reply.respond_to?(:[]) || reply.is_a?(Hash)
      raw_error_codes = reply["error-codes"] || reply[:"error-codes"] || reply["error_codes"] || reply[:error_codes]
      parsed_error_codes = Array(raw_error_codes).map(&:to_s)
      hostname = reply["hostname"] || reply[:hostname]
      score = reply["score"] || reply[:score]
      action_name = reply["action"] || reply[:action]
    end

    log_payload = {
      message: "reCAPTCHA verification failed",
      action: action,
      controller: controller_name,
      ip: request.remote_ip,
      user_agent: request.user_agent,
      recaptcha_error_codes: parsed_error_codes,
      recaptcha_hostname: hostname,
      recaptcha_score: score,
      recaptcha_action: action_name,
      recaptcha_reply_raw: reply
    }

    Rails.logger.warn(log_payload.to_json)
    end
end
