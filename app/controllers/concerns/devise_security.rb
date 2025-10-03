# frozen_string_literal: true

module DeviseSecurity
  extend ActiveSupport::Concern

  included do
    before_action :check_honeypot, only: [:create]
    before_action :check_recaptcha_configured, only: [:create]
  end

  private

  # Honeypot trap - hidden field that should remain empty
  # Bots often fill all fields, humans won't see it
  def check_honeypot
    honeypot_field = params[:website] || params.dig(resource_name, :website)
    
    if honeypot_field.present?
      Rails.logger.warn({
        message: "Bot detected via honeypot",
        controller: controller_name,
        action: action_name,
        ip: request.remote_ip,
        user_agent: request.user_agent,
        honeypot_value: honeypot_field,
        timestamp: Time.current.iso8601
      }.to_json)
      
      # Return success to fool the bot (don't reveal detection)
      head :ok
    end
  end

  # Ensure reCAPTCHA is configured in production
  def check_recaptcha_configured
    return unless Rails.env.production?
    
    site_key = ENV["RECAPTCHA_SITE_KEY"] || 
               Rails.application.credentials.dig(:recaptcha, :site_key)
    
    if site_key.blank?
      Rails.logger.error({
        message: "CRITICAL: reCAPTCHA not configured in production",
        controller: controller_name,
        action: action_name,
        ip: request.remote_ip,
        timestamp: Time.current.iso8601
      }.to_json)
      
      flash[:alert] = "Security verification is currently unavailable. Please contact support."
      redirect_to root_path
    end
  end
end
