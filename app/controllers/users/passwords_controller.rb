# frozen_string_literal: true

module Users
    class PasswordsController < Devise::PasswordsController
      include RecaptchaVerifiable
      include DeviseSecurity

      # POST /resource/password
      def create
        self.resource = resource_class.new(resource_params)

        if resource.email.blank?
          resource.errors.add(:email, "can't be blank")
          respond_with(resource)
          return
        end

        # Check for rate limiting before processing
        if rate_limited?
          handle_rate_limit
          return
        end

        unless verify_recaptcha_or_skip!(model: resource, action: "password_reset")
          respond_with(resource)
          return
        end

        log_password_reset_request
        super
      end

      # GET /resource/password/new
      def new
        # Set instance variables for rate limiting display
        @retry_after = session[:retry_after] || 0
        @is_rate_limited = session[:is_rate_limited] || false
        
        # Clear session variables after displaying
        session.delete(:retry_after)
        session.delete(:is_rate_limited)
        
        super
      end

      private

      def resource_params
        params.require(resource_name).permit(:email)
      end

      def log_recaptcha_failure(action)
      log_data = {
        message: "reCAPTCHA verification failed for password reset",
        action: action,
        email: resource&.email,
        ip: request.remote_ip,
        user_agent: request.user_agent,
        timestamp: Time.current.iso8601
      }
      Rails.logger.warn(log_data.to_json)
      end

      def log_password_reset_request
      log_data = {
        message: "Password reset requested",
        email: resource.email,
        ip: request.remote_ip,
        timestamp: Time.current.iso8601
      }
      Rails.logger.info(log_data.to_json)
      end

      def rate_limited?
        # Check if Rack::Attack has already flagged this request
        request.env["rack.attack.matched"] == "password_reset/ip" || 
        request.env["rack.attack.matched"] == "password_reset/email"
      end

      def handle_rate_limit
        # Get retry information from Rack::Attack
        retry_after = request.env["rack.attack.retry_after"] || 300
        minutes = (retry_after / 60.0).ceil
        time_text = minutes == 1 ? "1 minute" : "#{minutes} minutes"
        
        error_message = "Too many password reset attempts. Please try again in #{time_text}."
        
        # Set session variables for the view
        session[:retry_after] = retry_after
        session[:is_rate_limited] = true
        
        # Add error to the resource
        resource.errors.add(:base, error_message)
        
        # Log the rate limit
        log_data = {
          message: "Password reset rate limited",
          email: resource.email,
          ip: request.remote_ip,
          retry_after: retry_after,
          timestamp: Time.current.iso8601
        }
        Rails.logger.warn(log_data.to_json)
        
        # Render the form with error
        respond_with(resource)
      end
    end
end
