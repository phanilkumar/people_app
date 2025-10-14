class Users::SessionsController < Devise::SessionsController
  before_action :configure_sign_in_params, only: [:create]
  before_action :ensure_resource, only: [:new, :create]
  
  def new
    super
    # Ensure resource is always initialized
    self.resource = resource_class.new if resource.nil?
  end
  
  def create
    # Debug logging
    Rails.logger.info "SessionsController#create - params: #{params.inspect}"
    
    # Check if this is a phone login attempt
    phone_number = nil
    if params[:user] && params[:user][:phone_number].present?
      phone_number = params[:user][:phone_number]
    elsif params[:phone_number].present?
      phone_number = params[:phone_number]
    end
    
    # Check if phone_login flag is present (even if not in sanitized params)
    is_phone_login = params[:user] && params[:user][:phone_login] == 'true'
    
    if phone_number.present? || is_phone_login
      Rails.logger.info "Handling phone authentication for: #{phone_number}"
      handle_phone_authentication_with_number(phone_number)
    else
      Rails.logger.info "Handling email authentication"
      super # Handle email authentication normally
    end
  end
  
  def phone_otp_verification
    Rails.logger.info "=== PHONE OTP VERIFICATION PAGE LOADED ==="
    Rails.logger.info "phone_otp_verification - Session keys: #{session.keys.inspect}"
    Rails.logger.info "phone_otp_verification - Session pending_phone_user_id: #{session[:pending_phone_user_id]}"
    Rails.logger.info "phone_otp_verification - Session otp_data: #{session[:otp_data].inspect}"
    
    @user = User.find_by(id: session[:pending_phone_user_id])
    
    unless @user
      redirect_to new_user_session_path, alert: "Session expired. Please try again."
      return
    end
    
    # Pass the actual OTP from session to the view
    @otp_data = session[:otp_data]
    Rails.logger.info "phone_otp_verification - Session OTP data: #{@otp_data.inspect}"
    
    if @otp_data && @otp_data['code']  # Use string key
      @otp_letters = @otp_data['code'].split('-')[0] # Extract letters part (e.g., "JRH" from "JRH-6499")
      Rails.logger.info "phone_otp_verification - OTP letters: #{@otp_letters}"
    else
      Rails.logger.error "phone_otp_verification - No OTP data found in session"
      # Try to generate a new OTP if none exists
      if @user
        Rails.logger.info "phone_otp_verification - Attempting to generate new OTP for user #{@user.id}"
        otp_service = OtpService.new(user: @user, session: session)
        result = otp_service.send_otp
        
        if result[:success]
          @otp_data = session[:otp_data]
          @otp_letters = @otp_data['code'].split('-')[0]  # Use string key
          Rails.logger.info "phone_otp_verification - New OTP generated: #{@otp_letters}"
        else
          flash.now[:alert] = "Failed to generate OTP. Please try again."
          @otp_letters = "---" # Show placeholder
        end
      else
        flash.now[:alert] = "OTP not found. Please request a new OTP."
        @otp_letters = "---" # Show placeholder
      end
    end
  end
  
  def verify_phone_otp
    Rails.logger.info "=== OTP VERIFICATION STARTED ==="
    Rails.logger.info "verify_phone_otp - Params received: #{params.inspect}"
    Rails.logger.info "verify_phone_otp - OTP code param: #{params[:otp_code]}"
    Rails.logger.info "verify_phone_otp - Session pending_phone_user_id: #{session[:pending_phone_user_id]}"
    Rails.logger.info "verify_phone_otp - Session otp_data: #{session[:otp_data].inspect}"
    
    @user = User.find_by(id: session[:pending_phone_user_id])
    
    unless @user
      Rails.logger.error "verify_phone_otp - No user found in session"
      redirect_to new_user_session_path, alert: "Session expired. Please try again."
      return
    end
    
    # Check if OTP code is provided
    unless params[:otp_code].present?
      Rails.logger.error "verify_phone_otp - No OTP code provided"
      flash.now[:alert] = "Please enter the OTP code"
      
      # Restore @otp_letters for the view (use string key)
      if session[:otp_data] && session[:otp_data]['code']
        @otp_data = session[:otp_data]
        @otp_letters = @otp_data['code'].split('-')[0]
      end
      
      render :phone_otp_verification
      return
    end
    
    Rails.logger.info "OTP verification - Expected OTP: #{session[:otp_data]['code'] if session[:otp_data]}"
    Rails.logger.info "OTP verification - Received OTP: #{params[:otp_code]}"
    
    # If session OTP data is nil, generate error
    if session[:otp_data].nil?
      Rails.logger.error "OTP verification - Session OTP data is nil"
      redirect_to new_user_session_path, alert: "OTP expired. Please request a new OTP."
      return
    end
    
    otp_service = OtpService.new(user: @user, session: session)
    result = otp_service.verify_otp(params[:otp_code])
    
    if result[:success]
      Rails.logger.info "✅ OTP verification successful - signing in user #{@user.id}"
      
      # Clear session data
      session.delete(:pending_phone_user_id)
      session.delete(:otp_data)
      
      # Sign in the user using Devise
      sign_in(@user, scope: :user)
      
      Rails.logger.info "User signed in successfully: #{@user.id}"
      Rails.logger.info "Current user after sign in: #{current_user&.id}"
      Rails.logger.info "User signed in status: #{user_signed_in?}"
      
      # Use Devise's after_sign_in_path_for method
      redirect_path = stored_location_for(:user) || root_path
      Rails.logger.info "Redirecting to: #{redirect_path}"
      
      # Redirect with notice
      redirect_to redirect_path, notice: "Successfully signed in!"
    else
      Rails.logger.error "❌ OTP verification failed: #{result[:message]}"
      
      # Restore @otp_letters for the view (use string key)
      if session[:otp_data] && session[:otp_data]['code']
        @otp_data = session[:otp_data]
        @otp_letters = @otp_data['code'].split('-')[0]
      end
      
      flash.now[:alert] = result[:message]
      render :phone_otp_verification
    end
  end
  
  def resend_phone_otp
    @user = User.find(session[:pending_phone_user_id]) if session[:pending_phone_user_id]
    
    unless @user
      redirect_to new_user_session_path, alert: "Session expired"
      return
    end
    
    Rails.logger.info "resend_phone_otp - Before resend, session OTP data: #{session[:otp_data].inspect}"
    
    otp_service = OtpService.new(user: @user, session: session)
    result = otp_service.resend_otp
    
    Rails.logger.info "resend_phone_otp - After resend, session OTP data: #{session[:otp_data].inspect}"
    Rails.logger.info "resend_phone_otp - Resend result: #{result.inspect}"
    
    if result[:success]
      redirect_to phone_otp_verification_path, notice: "OTP resent successfully"
    else
      redirect_to phone_otp_verification_path, alert: "Failed to resend OTP"
    end
  end
  
  private
  
  def handle_phone_authentication_with_number(phone_number)
    # Normalize the phone number before lookup
    normalized_phone = normalize_phone_number(phone_number)
    @user = User.find_by(phone_number: normalized_phone)
    
    if @user
      # Clear any existing session data first
      session.delete(:otp_data)
      session.delete(:pending_phone_user_id)
      
      # Set the pending user ID first
      session[:pending_phone_user_id] = @user.id
      Rails.logger.info "handle_phone_authentication_with_number - Set pending_phone_user_id: #{session[:pending_phone_user_id]}"
      
      # Force session to be saved
      session.save if session.respond_to?(:save)
      
      otp_service = OtpService.new(user: @user, session: session)
      result = otp_service.send_otp
      
      Rails.logger.info "handle_phone_authentication_with_number - OTP result: #{result.inspect}"
      Rails.logger.info "handle_phone_authentication_with_number - Session after OTP: #{session[:otp_data].inspect}"
      Rails.logger.info "handle_phone_authentication_with_number - Session keys: #{session.keys.inspect}"
      
      if result[:success]
        Rails.logger.info "handle_phone_authentication_with_number - Redirecting to phone_otp_verification_path"
        redirect_to phone_otp_verification_path, notice: "OTP sent to your phone"
      else
        flash.now[:alert] = "Failed to send OTP. Please try again."
        render :new
      end
    else
      flash.now[:alert] = "Phone number not found"
      render :new
    end
  end
  
  def handle_phone_authentication
    phone_number = params[:user][:phone_number]
    handle_phone_authentication_with_number(phone_number)
  end
  
  def configure_sign_in_params
    devise_parameter_sanitizer.permit(:sign_in, keys: [:phone_number, :otp_code])
  end
  
  def ensure_resource
    # Ensure resource is initialized for forms
    if resource.nil?
      self.resource = resource_class.new
      # Pre-populate with any existing parameters
      if params[:user].present?
        self.resource.assign_attributes(sign_in_params)
      end
    end
  end
  
  def normalize_phone_number(phone_number)
    return phone_number if phone_number.blank?
    
    digits_only = phone_number.gsub(/\D/, "")
    # Take the last 10 digits to ignore leading country/zero prefixes
    local_ten = digits_only[-10, 10]
    
    if local_ten&.match?(/\A[6-9]\d{9}\z/)
      "+91#{local_ten}"
    else
      phone_number
    end
  end
end
