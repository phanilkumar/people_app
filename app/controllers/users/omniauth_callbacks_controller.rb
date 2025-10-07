class Users::OmniauthCallbacksController < Devise::OmniauthCallbacksController
  def google_oauth2
    auth = oauth_auth
    unless auth
      session["devise.google_data"] = (request.env["omniauth.auth"] || {}).except(:extra) rescue nil
      return redirect_to root_path, alert: "Authentication failed. Please try again."
    end
    oauth_source = request.env["omniauth.params"]&.dig("oauth_source")
    result = User.from_omniauth(auth, oauth_source)
    @user = result[:user]
    status = result[:status]

    case status
    when :existing
      # User already exists with this OAuth provider
      if oauth_source == "signup"
        # User tried to sign up but account already exists - redirect to login
        flash[:alert] = "An account with this email already exists. Please sign in instead of creating a new account."
        redirect_to new_user_session_path
      else
        # User is signing in normally
        flash[:notice] = "Welcome back! You're already signed in with Google."
        sign_in_and_redirect @user, event: :authentication
      end
    when :updated
      # Existing user account was updated (linked) with Google
      flash[:notice] = "Your account has been successfully linked with Google. You can now sign in with Google in the future."
      session.delete("devise.google_data")
      sign_in_and_redirect @user, event: :authentication
    when :new
      flash[:notice] = "successfully signed in"
      session.delete("devise.google_data")
      sign_in_and_redirect(@user, event: :authentication)
    when :not_found
      # First-time OAuth: stash data and send to Devise sign up to collect phone
      session["devise.oauth_data"] = {
        email: @user.email,
        name: @user.name,
        image: @user.image,
        provider: @user.provider,
        uid: @user.uid
      }
      redirect_to new_user_registration_path, notice: "Please complete your registration by adding your phone number."
    end
  rescue => e
    Rails.logger.error "OAuth error: #{e.message}"
    Rails.logger.error e.backtrace.join("\n")
    session["devise.google_data"] = (request.env["omniauth.auth"] || {}).except(:extra) rescue nil
    redirect_to new_user_registration_url, alert: "Authentication failed. Please try again."
  end

  def failure
    session["devise.google_data"] = (request.env["omniauth.auth"] || {}).except(:extra) rescue nil
    redirect_to root_path
  end

  # Ensure provider route responds in test by redirecting to callback
  def passthru
    if Rails.env.test?
      redirect_to "https://accounts.google.com/o/oauth2/auth", allow_other_host: true
    else
      super
    end
  end

  private

  def oauth_auth
    auth = request.env["omniauth.auth"]
    return auth if auth.present?

    # In test environment, try to get mock auth
    if Rails.env.test?
      mock = OmniAuth.config.mock_auth[:google_oauth2] rescue nil
      return mock if mock.present?
    end

    nil
  end
end
