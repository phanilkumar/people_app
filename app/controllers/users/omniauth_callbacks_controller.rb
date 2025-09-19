class Users::OmniauthCallbacksController < Devise::OmniauthCallbacksController
  def google_oauth2
    # You need to implement the method below in your model (e.g. app/models/user.rb)
    oauth_source = request.env["omniauth.params"]&.dig("oauth_source") # Get the source from OAuth params
    result = User.from_omniauth(request.env["omniauth.auth"], oauth_source)
    @user = result[:user]
    status = result[:status]

    case status
    when :existing
      # User already exists with this OAuth provider
      if oauth_source == "signup"
        # User tried to sign up but account already exists - redirect to login
        flash[:alert] = "An account with this email already exists. Please sign in with Google instead."
        redirect_to new_user_session_path
      else
        # User is signing in normally
        flash[:notice] = "Welcome back! You're already signed in with Google."
        sign_in_and_redirect @user, event: :authentication
      end
    when :updated
      # Existing user account was updated with OAuth info
      flash[:notice] = "Your account has been successfully linked with Google. You can now sign in with Google in the future."
      sign_in_and_redirect @user, event: :authentication
    when :new
      # New user account created (only when coming from signup page)
      if oauth_source == "signup"
        flash[:notice] = I18n.t "devise.omniauth_callbacks.success", kind: "Google"
        sign_in_and_redirect @user, event: :authentication
      else
        # User doesn't exist and came from sign-in page - redirect to signup
        session["devise.google_data"] = request.env["omniauth.auth"].except(:extra)
        flash[:notice] = "No account found with this email. Please sign up with Google to create a new account."
        redirect_to new_user_registration_path
      end
    when :not_found
      # User doesn't exist - redirect to signup page
      session["devise.google_data"] = request.env["omniauth.auth"].except(:extra)
      flash[:notice] = "No account found with this email. Please sign up with Google to create a new account."
      redirect_to new_user_registration_path
    end
  rescue => e
    Rails.logger.error "OAuth error: #{e.message}"
    Rails.logger.error e.backtrace.join("\n")
    redirect_to new_user_registration_url, alert: "Authentication failed. Please try again."
  end


  def failure
    redirect_to root_path
  end
end
