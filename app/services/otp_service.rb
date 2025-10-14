class OtpService
  OTP_EXPIRY_MINUTES = 3
  OTP_LENGTH = 7 # ABC-1234 format
  
  def initialize(user:, session:)
    @user = user
    @session = session
  end
  
  def generate_otp
    # Generate ABC-1234 format
    letters = (0...3).map { ('A'..'Z').to_a[rand(26)] }.join
    numbers = (0...4).map { rand(10) }.join
    "#{letters}-#{numbers}"
  end
  
  def send_otp
    otp = generate_otp
    expires_at = Time.current + OTP_EXPIRY_MINUTES.minutes
    
    # Store in session with string keys (Rails default)
    @session[:otp_data] = {
      'code' => otp,
      'expires_at' => expires_at.to_i,
      'attempts' => 0,
      'user_id' => @user.id
    }
    
    # Force session to be saved
    @session.save if @session.respond_to?(:save)
    
    # Debug logging
    Rails.logger.info "OTP generated: #{otp}"
    Rails.logger.info "OTP stored in session: #{@session[:otp_data].inspect}"
    Rails.logger.info "Session keys after storing OTP: #{@session.keys.inspect}"
    
    # Send via your existing messaging service
    send_otp_message(otp)
    
    { success: true, otp: otp, expires_at: expires_at }
  end
  
  def verify_otp(entered_otp)
    Rails.logger.info "OtpService#verify_otp - Entered OTP: #{entered_otp}"
    
    otp_data = @session[:otp_data]
    Rails.logger.info "OtpService#verify_otp - Session OTP data: #{otp_data.inspect}"
    
    return { success: false, message: "OTP expired or not found" } unless otp_data
    
    # IMPORTANT: Use string keys, not symbol keys!
    # Rails session stores with string keys by default
    stored_code = otp_data['code']
    expires_at_value = otp_data['expires_at']
    attempts = otp_data['attempts'] || 0
    
    Rails.logger.info "OtpService#verify_otp - Stored code: #{stored_code}"
    Rails.logger.info "OtpService#verify_otp - expires_at value: #{expires_at_value} (type: #{expires_at_value.class})"
    
    # Convert to integer if it's a string
    if expires_at_value.is_a?(String)
      expires_at_value = expires_at_value.to_i
    end
    
    # Check if expires_at is present and valid
    unless expires_at_value && expires_at_value.is_a?(Numeric) && expires_at_value > 0
      Rails.logger.error "OtpService#verify_otp - OTP data corrupted, expires_at missing or invalid: #{expires_at_value.inspect}"
      @session.delete(:otp_data)
      return { success: false, message: "OTP data corrupted, please request a new OTP" }
    end
    
    # Check expiry
    if Time.current > Time.at(expires_at_value)
      Rails.logger.error "OtpService#verify_otp - OTP expired"
      @session.delete(:otp_data)
      return { success: false, message: "OTP has expired" }
    end
    
    # Verify OTP - compare in uppercase
    Rails.logger.info "OtpService#verify_otp - Comparing '#{stored_code}' with '#{entered_otp.upcase}'"
    
    if stored_code == entered_otp.upcase
      Rails.logger.info "✅ OtpService#verify_otp - OTP verification successful"
      @session.delete(:otp_data)
      { success: true }
    else
      Rails.logger.error "❌ OtpService#verify_otp - OTP verification failed"
      
      # Increment attempts (use string key)
      attempts += 1
      otp_data['attempts'] = attempts
      @session[:otp_data] = otp_data
      
      if attempts >= 3
        Rails.logger.error "OtpService#verify_otp - Too many failed attempts"
        @session.delete(:otp_data)
        return { success: false, message: "Too many failed attempts. Please request a new OTP." }
      end
      
      { success: false, message: "Invalid OTP. #{3 - attempts} attempts remaining." }
    end
  end
  
  def resend_otp
    # Clear existing OTP data
    @session.delete(:otp_data)
    send_otp
  end
  
  def otp_expired?
    otp_data = @session[:otp_data]
    return true unless otp_data
    
    expires_at_value = otp_data['expires_at']  # Use string key
    expires_at_value = expires_at_value.to_i if expires_at_value.is_a?(String)
    
    return true unless expires_at_value && expires_at_value.is_a?(Numeric) && expires_at_value > 0
    Time.current > Time.at(expires_at_value)
  end
  
  def remaining_time
    otp_data = @session[:otp_data]
    return 0 unless otp_data
    
    expires_at_value = otp_data['expires_at']  # Use string key
    expires_at_value = expires_at_value.to_i if expires_at_value.is_a?(String)
    
    return 0 unless expires_at_value && expires_at_value.is_a?(Numeric) && expires_at_value > 0
    remaining = Time.at(expires_at_value) - Time.current
    [remaining.to_i, 0].max
  end
  
  private
  
  def send_otp_message(otp)
    # Integrate with your existing WhatsApp/SMS service
    # This should call your current messaging service
    Rails.logger.info "OTP for #{@user.phone_number}: #{otp}"
    
    # TODO: Replace with actual messaging service integration
    # Example integration:
    # WhatsAppBusinessService.new.send_otp(@user.phone_number, otp)
    # SmsService.new.send_otp(@user.phone_number, otp)
  end
end
