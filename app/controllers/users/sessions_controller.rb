class Users::SessionsController < Devise::SessionsController
  # Remove ensure_resource from before_action for :new - it conflicts with Devise
  before_action :configure_sign_in_params, only: [ :create ]

  # Let Devise handle the new action - don't override unless necessary
  # If you need custom logic, add it here without calling super twice
  def new
    super
  end

  def create
    Rails.logger.info "SessionsController#create - params: #{params.inspect}"

    # Check if this is a phone login attempt
    phone_number = extract_phone_number
    is_phone_login = params.dig(:user, :phone_login) == "true"

    if phone_number.present? || is_phone_login
      Rails.logger.info "Handling phone authentication for: #{phone_number}"
      handle_phone_authentication(phone_number)
    else
      Rails.logger.info "Handling email authentication"
      super # Handle email authentication normally
    end
  end

  def phone_otp_verification
    log_verification_page_load

    @user = find_pending_user
    return redirect_to_login("Session expired. Please try again.") unless @user

    initialize_otp_verification_view

    # Generate new OTP if current one is invalid
    generate_new_otp_if_needed if @otp_letters == "---"
  end

  def verify_phone_otp
    log_verification_start

    @user = find_pending_user
    return redirect_to_login("Session expired. Please try again.") unless @user

    # Validate OTP submission
    return handle_verification_error("Please enter the OTP code") unless params[:otp_code].present?
    return handle_verification_error("Invalid OTP format. Please enter the complete OTP.") unless valid_otp_format?
    return redirect_to_login("OTP expired. Please request a new OTP.") if session[:otp_data].nil?

    log_otp_comparison

    # Verify and process OTP
    process_otp_verification
  end

  def resend_phone_otp
    @user = find_pending_user
    return redirect_to_login("Session expired") unless @user

    Rails.logger.info "Resending OTP for user: #{@user.id}"

    result = OtpService.new(user: @user, session: session).resend_otp
    Rails.logger.info "Resend result: #{result.inspect}"

    if result[:success]
      # Track resend count in session for UI feedback (optional)
      session[:otp_resend_count] ||= 0
      session[:otp_resend_count] += 1

      redirect_to phone_otp_verification_path,
        notice: "OTP resent successfully. Please check your phone."
    else
      redirect_to phone_otp_verification_path,
        alert: "Failed to resend OTP. Please try again."
    end
  rescue ActionDispatch::Request::Session::DisabledSessionError
    # This can happen if Rack::Attack blocks the request
    redirect_to phone_otp_verification_path,
      alert: "Too many resend attempts. Please wait a moment and try again."
  end

  private

  # ============================================================================
  # Phone Authentication Methods
  # ============================================================================

  def handle_phone_authentication(phone_number)
    normalized_phone = normalize_phone_number(phone_number)
    @user = User.find_by(phone_number: normalized_phone)

    unless @user
      flash.now[:alert] = "Phone number not found"
      self.resource = resource_class.new
      return render :new
    end

    clear_session_data
    initiate_otp_flow
  end

  def initiate_otp_flow
    session[:pending_phone_user_id] = @user.id
    Rails.logger.info "Set pending_phone_user_id: #{@user.id}"

    result = OtpService.new(user: @user, session: session).send_otp
    Rails.logger.info "OTP send result: #{result.inspect}"

    if result[:success]
      redirect_to phone_otp_verification_path, notice: "OTP sent to your phone"
    else
      flash.now[:alert] = "Failed to send OTP. Please try again."
      self.resource = resource_class.new
      render :new
    end
  end

  # ============================================================================
  # OTP Verification Methods
  # ============================================================================

  def initialize_otp_verification_view
    @otp_letters = extract_otp_letters
    @otp_data = session[:otp_data]
    @remaining_time = calculate_remaining_time

    Rails.logger.info "OTP letters extracted: #{@otp_letters}"
  end

  def generate_new_otp_if_needed
    Rails.logger.warn "No valid OTP found, attempting to generate new OTP"

    result = OtpService.new(user: @user, session: session).send_otp

    if result[:success]
      @otp_data = session[:otp_data]
      @otp_letters = extract_otp_letters
      Rails.logger.info "New OTP generated: #{@otp_letters}"
    else
      flash.now[:alert] = "Failed to generate OTP. Please try again."
    end
  end

  def process_otp_verification
    otp_service = OtpService.new(user: @user, session: session)
    result = otp_service.verify_otp(params[:otp_code])

    if result[:success]
      handle_successful_verification
    else
      Rails.logger.error "❌ OTP verification failed: #{result[:message]}"
      handle_verification_error(result[:message])
    end
  end

  def handle_successful_verification
    Rails.logger.info "✅ OTP verification successful - signing in user #{@user.id}"

    clear_session_data
    sign_in(@user, scope: :user)

    Rails.logger.info "User signed in successfully: #{@user.id}"

    redirect_path = stored_location_for(:user) || root_path
    redirect_to redirect_path, notice: "Successfully signed in!"
  end

  def handle_verification_error(message)
    initialize_otp_verification_view
    flash.now[:alert] = message
    render :phone_otp_verification
  end

  # ============================================================================
  # Helper Methods
  # ============================================================================

  def extract_phone_number
    params.dig(:user, :phone_number).presence || params[:phone_number].presence
  end

  def find_pending_user
    User.find_by(id: session[:pending_phone_user_id])
  end

  def redirect_to_login(alert_message)
    redirect_to new_user_session_path, alert: alert_message
  end

  def clear_session_data
    session.delete(:otp_data)
    session.delete(:pending_phone_user_id)
  end

  def valid_otp_format?
    params[:otp_code].match?(/^[A-Z]{3}-\d{4}$/)
  end

  # Extract OTP letters from session safely
  def extract_otp_letters
    return "---" unless session[:otp_data].is_a?(Hash)

    code = session[:otp_data]["code"]
    return "---" unless code.is_a?(String) && code.include?("-")

    code.split("-")[0]
  rescue StandardError => e
    Rails.logger.error "Error extracting OTP letters: #{e.message}"
    "---"
  end

  # Calculate remaining OTP time
  def calculate_remaining_time
    return 0 unless session[:otp_data].is_a?(Hash)

    expires_at = session[:otp_data]["expires_at"]
    expires_at = expires_at.to_i if expires_at.is_a?(String)

    return 0 unless expires_at.is_a?(Numeric) && expires_at > 0

    remaining = Time.at(expires_at) - Time.current
    [ remaining.to_i, 0 ].max
  rescue StandardError => e
    Rails.logger.error "Error calculating remaining time: #{e.message}"
    0
  end

  def normalize_phone_number(phone_number)
    return if phone_number.nil? || phone_number.to_s.strip.empty?

    digits_only = phone_number.to_s.gsub(/\D/, "")
    # Take the last 10 digits to ignore leading country/zero prefixes
    local_ten = digits_only[-10, 10]

    if local_ten&.match?(/\A[6-9]\d{9}\z/)
      "+91#{local_ten}"
    else
      phone_number.to_s
    end
  end

  # ============================================================================
  # Logging Methods
  # ============================================================================

  def log_verification_page_load
    Rails.logger.info "=== PHONE OTP VERIFICATION PAGE LOADED ==="
    Rails.logger.info "Session keys: #{session.keys.inspect}"
    Rails.logger.info "Session pending_phone_user_id: #{session[:pending_phone_user_id]}"
    Rails.logger.info "Session otp_data: #{session[:otp_data].inspect}"
  end

  def log_verification_start
    Rails.logger.info "=== OTP VERIFICATION STARTED ==="
    Rails.logger.info "Params: #{params.inspect}"
    Rails.logger.info "OTP code param: #{params[:otp_code]}"
  end

  def log_otp_comparison
    Rails.logger.info "Expected OTP: #{session[:otp_data]['code']}"
    Rails.logger.info "Received OTP: #{params[:otp_code]}"
  end

  # ============================================================================
  # Devise Configuration
  # ============================================================================

  def configure_sign_in_params
    devise_parameter_sanitizer.permit(:sign_in, keys: [ :phone_number, :phone_login ])
  end
end
