# frozen_string_literal: true

Recaptcha.configure do |config|
  # Fetch keys from environment variables or credentials
  site_key = ENV["RECAPTCHA_SITE_KEY"] ||
             Rails.application.credentials.dig(:recaptcha, :site_key)
  secret_key = ENV["RECAPTCHA_SECRET_KEY"] ||
               Rails.application.credentials.dig(:recaptcha, :secret_key)

  # Configure only if keys are present
  if site_key.present? && secret_key.present?
    config.site_key = site_key
    config.secret_key = secret_key

    # Log successful configuration (never log actual keys!)
    masked_key = "...#{site_key.last(4)}"
    Rails.logger.info("reCAPTCHA initialized with site_key: #{masked_key}")
  else
    # Handle missing keys based on environment
    case Rails.env
    when "production"
      # In production, missing keys should be an error
      error_msg = "reCAPTCHA keys are required in production but not found"
      Rails.logger.error(error_msg)

      # Uncomment to make missing keys a fatal error:
      # raise error_msg
    when "test"
      # In test, it's expected that keys might not be set
      Rails.logger.debug("reCAPTCHA disabled in test environment")
    when "development"
      # In development, warn but allow
      Rails.logger.warn("reCAPTCHA keys not configured - verification will be skipped")
    end
  end

  # Optional: Enterprise reCAPTCHA configuration
  # config.enterprise = ENV["RECAPTCHA_ENTERPRISE"] == "true"

  # Optional: Use recaptcha.net for regions where google.com is blocked
  # if ENV["RECAPTCHA_USE_NET"] == "true"
  #   config.api_server_url = "https://www.recaptcha.net/recaptcha/api.js"
  #   config.verify_url = "https://www.recaptcha.net/recaptcha/api/siteverify"
  # end

  # Optional: Custom timeout for verification requests
  # config.timeout = 5

  # Optional: Skip verification for specific IPs (useful for testing)
  # config.skip_verify_env = %w[RECAPTCHA_SKIP_ENV]
end
