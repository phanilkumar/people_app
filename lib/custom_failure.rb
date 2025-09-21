class CustomFailure < Devise::FailureApp
  def respond
    if http_auth?
      http_auth
    else
      redirect
    end
  end

  def redirect_url
    "/users/sign_in"
  end

  def i18n_message(default = nil)
    if current_user_candidate&.access_locked?
      @custom_flash_type = :alert
      return "Your account is locked for 15 minutes. An email has been sent with unlock instructions."
    end

    remaining_attempts = Devise.maximum_attempts - current_user_candidate_failed_attempts

    if warden_message == :last_attempt || remaining_attempts == 1
      @custom_flash_type = :warning
      return "Warning: 1 attempt remaining before account lockout"
    end

    if remaining_attempts == 2
      @custom_flash_type = :warning
      return "Warning: 2 attempts remaining before account lockout"
    end

    super
  end

  def flash_type
    @custom_flash_type || super
  end

  private

  def current_user_candidate
    return @current_user_candidate if defined?(@current_user_candidate)
    email = params.dig(:user, :email)
    @current_user_candidate = email.present? ? User.find_by(email: email) : nil
  end

  def current_user_candidate_failed_attempts
    current_user_candidate&.failed_attempts.to_i
  end
end


