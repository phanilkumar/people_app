# frozen_string_literal: true

module Users
  class UnlocksController < Devise::UnlocksController
    include RecaptchaVerifiable
    include DeviseSecurity

    # POST /resource/unlock
    def create
      self.resource = resource_class.new(resource_params)

      if resource.email.blank?
        resource.errors.add(:email, "can't be blank")
        respond_with(resource)
        return
      end

        unless verify_recaptcha_or_skip!(model: resource, action: "unlock_resend")
          respond_with(resource)
          return
        end

      log_unlock_request
      super
    end

    private

    def resource_params
      params.require(resource_name).permit(:email)
    end

    def log_recaptcha_failure(action)
      log_data = {
        message: "reCAPTCHA verification failed for unlock resend",
        action: action,
        email: resource&.email,
        ip: request.remote_ip,
        user_agent: request.user_agent,
        timestamp: Time.current.iso8601
      }
      Rails.logger.warn(log_data.to_json)
    end

    def log_unlock_request
      log_data = {
        message: "Unlock instructions requested",
        email: resource.email,
        ip: request.remote_ip,
        timestamp: Time.current.iso8601
      }
      Rails.logger.info(log_data.to_json)
    end
  end
end
