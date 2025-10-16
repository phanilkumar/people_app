class OtpService
  # Environment variable configuration with fallback defaults
  OTP_EXPIRY_MINUTES = ENV.fetch('OTP_EXPIRY_MINUTES', 3).to_i
  OTP_LENGTH = ENV.fetch('OTP_LENGTH', 7).to_i # ABC-1234 format
  MAX_ATTEMPTS = ENV.fetch('OTP_MAX_ATTEMPTS', 3).to_i

  def initialize(user:, session:)
    @user = user
    @session = session
  end

  def generate_otp
    # Generate ABC-1234 format (3 letters, hyphen, 4 numbers)
    letters = Array.new(3) { ('A'..'Z').to_a.sample }.join
    numbers = Array.new(4) { rand(10) }.join
    "#{letters}-#{numbers}"
  end

  def send_otp
    otp = generate_otp
    expires_at = Time.current + OTP_EXPIRY_MINUTES.minutes

    # Store in session with STRING keys (Rails session default)
    @session[:otp_data] = {
      "code" => otp,
      "expires_at" => expires_at.to_i,
      "attempts" => 0,
      "user_id" => @user.id
    }

    # Force session to be saved
    @session.save if @session.respond_to?(:save)

    Rails.logger.info "OTP generated: #{otp} for user #{@user.id} (expires in #{OTP_EXPIRY_MINUTES} minutes)"

    # Send via messaging service
    send_result = send_otp_message(otp)

    if send_result
      { success: true, otp: otp, expires_at: expires_at }
    else
      @session.delete(:otp_data)
      { success: false, message: "Failed to send OTP" }
    end
  end

  def verify_otp(entered_otp)
    Rails.logger.info "OTP verification - Entered: #{entered_otp}"

    otp_data = @session[:otp_data]
    Rails.logger.info "OTP verification - Session data: #{otp_data.inspect}"

    # Validate session data exists
    unless otp_data.is_a?(Hash)
      Rails.logger.error "OTP data not found or invalid"
      return { success: false, message: "OTP expired or not found" }
    end

    # Extract data using STRING keys (Rails default)
    stored_code = otp_data["code"]
    expires_at_value = otp_data["expires_at"]
    attempts = otp_data["attempts"] || 0

    Rails.logger.info "OTP verification - Stored code: #{stored_code}, attempts: #{attempts}"

    # Validate stored code format
    unless stored_code.is_a?(String) && stored_code.match?(/^[A-Z]{3}-\d{4}$/)
      Rails.logger.error "OTP data corrupted - invalid code format"
      @session.delete(:otp_data)
      return { success: false, message: "OTP data corrupted. Please request a new OTP." }
    end

    # Convert expires_at to integer if it's a string
    expires_at_value = expires_at_value.to_i if expires_at_value.is_a?(String)

    # Validate expires_at
    unless expires_at_value.is_a?(Numeric) && expires_at_value > 0
      Rails.logger.error "OTP data corrupted - invalid expires_at"
      @session.delete(:otp_data)
      return { success: false, message: "OTP data corrupted. Please request a new OTP." }
    end

    # Check expiry
    if Time.current > Time.at(expires_at_value)
      Rails.logger.error "OTP expired"
      @session.delete(:otp_data)
      return { success: false, message: "OTP has expired" }
    end

    # Normalize and compare OTPs (case-insensitive)
    entered_otp_normalized = entered_otp.to_s.upcase.strip
    stored_code_normalized = stored_code.upcase.strip

    Rails.logger.info "OTP verification - Comparing: '#{stored_code_normalized}' vs '#{entered_otp_normalized}'"

    if stored_code_normalized == entered_otp_normalized
      Rails.logger.info "✅ OTP verification successful"
      @session.delete(:otp_data)
      { success: true }
    else
      Rails.logger.error "❌ OTP verification failed - Code mismatch"

      # Increment attempts
      attempts += 1
      otp_data["attempts"] = attempts
      @session[:otp_data] = otp_data

      # Check if max attempts reached
      if attempts >= MAX_ATTEMPTS
        Rails.logger.error "Max attempts (#{MAX_ATTEMPTS}) reached"
        @session.delete(:otp_data)
        return { success: false, message: "Too many failed attempts. Please request a new OTP." }
      end

      { success: false, message: "Invalid OTP. #{MAX_ATTEMPTS - attempts} #{(MAX_ATTEMPTS - attempts) == 1 ? 'attempt' : 'attempts'} remaining." }
    end
  end

  def resend_otp
    Rails.logger.info "Resending OTP - clearing existing session data"
    # Clear existing OTP data
    @session.delete(:otp_data)
    
    # Generate and send new OTP
    send_otp
  end

  def otp_expired?
    otp_data = @session[:otp_data]
    return true unless otp_data.is_a?(Hash)

    expires_at_value = otp_data["expires_at"]
    expires_at_value = expires_at_value.to_i if expires_at_value.is_a?(String)

    return true unless expires_at_value.is_a?(Numeric) && expires_at_value > 0
    
    Time.current > Time.at(expires_at_value)
  rescue StandardError => e
    Rails.logger.error "Error checking OTP expiry: #{e.message}"
    true
  end

  def remaining_time
    otp_data = @session[:otp_data]
    return 0 unless otp_data.is_a?(Hash)

    expires_at_value = otp_data["expires_at"]
    expires_at_value = expires_at_value.to_i if expires_at_value.is_a?(String)

    return 0 unless expires_at_value.is_a?(Numeric) && expires_at_value > 0
    
    remaining = Time.at(expires_at_value) - Time.current
    [remaining.to_i, 0].max
  rescue StandardError => e
    Rails.logger.error "Error calculating remaining time: #{e.message}"
    0
  end

  private

  def send_otp_message(otp)
    # Log OTP for development (remove in production)
    Rails.logger.info "Sending OTP to #{@user.phone_number}: #{otp}"

    # TODO: Integrate with your SMS/WhatsApp service
    # Examples:
    # 
    # For Twilio:
    # TwilioService.new.send_sms(@user.phone_number, "Your OTP is: #{otp}")
    # 
    # For WhatsApp Business API:
    # WhatsAppService.new.send_message(@user.phone_number, "Your OTP is: #{otp}")
    # 
    # For AWS SNS:
    # AwsSnsService.new.send_sms(@user.phone_number, "Your OTP is: #{otp}")

    # Return true for development mode (always succeeds)
    # In production, return the result from your messaging service
    if Rails.env.development? || Rails.env.test?
      true
    else
      # Replace with actual service call
      # Example:
      # begin
      #   result = YourMessagingService.send(
      #     to: @user.phone_number,
      #     message: "Your OTP is: #{otp}. Valid for #{OTP_EXPIRY_MINUTES} minutes."
      #   )
      #   result.success?
      # rescue => e
      #   Rails.logger.error "Failed to send OTP: #{e.message}"
      #   false
      # end
      
      true # Temporary - replace with actual implementation
    end
  end
end
