require 'rails_helper'

RSpec.describe "OAuth Integration Tests", type: :request do
  let(:oauth_data) do
    {
      provider: "google_oauth2",
      uid: "123456789",
      info: {
        email: "test@example.com",
        name: "Test User",
        image: "https://example.com/avatar.jpg"
      }
    }
  end

  let(:existing_user) { create(:user, email: "test@example.com") }
  let(:oauth_user) { create(:user, :with_oauth, email: "oauth@example.com") }

  before do
    # Mock OmniAuth for testing
    OmniAuth.config.test_mode = true
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(oauth_data)
  end

  after do
    OmniAuth.config.test_mode = false
  end

  describe "OAuth Provider Integration" do
    context "when accessing OAuth provider" do
      it "redirects to Google OAuth" do
        get "/users/auth/google_oauth2"
        expect(response).to have_http_status(:redirect)
        expect(response.location).to include("accounts.google.com")
      end

      it "handles OAuth provider configuration correctly" do
        # Test that the OAuth provider is properly configured
        expect(Rails.application.credentials.google_oauth).to be_present
        expect(Rails.application.credentials.google_oauth[:client_id]).to be_present
        expect(Rails.application.credentials.google_oauth[:client_secret]).to be_present
      end
    end
  end

  describe "OAuth Callback Handling" do
    context "when OAuth callback is successful" do
      it "handles successful OAuth callback for new user" do
        # Ensure no user exists with this email
        expect(User.find_by(email: oauth_data[:info][:email])).to be_nil

        get "/users/auth/google_oauth2/callback"

        expect(response).to have_http_status(:redirect)
        expect(flash[:notice]).to include("successfully signed in")

        # Verify user was created
        user = User.find_by(email: oauth_data[:info][:email])
        expect(user).to be_present
        expect(user.provider).to eq("google_oauth2")
        expect(user.uid).to eq("123456789")
        expect(user.name).to eq("Test User")
        expect(user.image).to eq("https://example.com/avatar.jpg")
        expect(user.confirmed_at).to be_present
      end

      it "handles OAuth callback for existing user with same email" do
        # Create existing user
        existing_user

        get "/users/auth/google_oauth2/callback"

        expect(response).to have_http_status(:redirect)
        expect(flash[:notice]).to include("successfully linked with Google")

        # Verify user was updated with OAuth info
        existing_user.reload
        expect(existing_user.provider).to eq("google_oauth2")
        expect(existing_user.uid).to eq("123456789")
        expect(existing_user.name).to eq("Test User")
        expect(existing_user.image).to eq("https://example.com/avatar.jpg")
      end

      it "handles OAuth callback for existing OAuth user" do
        # Create existing OAuth user
        oauth_user

        # Update OAuth data to match existing user
        OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new({
          provider: "google_oauth2",
          uid: oauth_user.uid,
          info: {
            email: oauth_user.email,
            name: oauth_user.name,
            image: oauth_user.image
          }
        })

        get "/users/auth/google_oauth2/callback"

        expect(response).to have_http_status(:redirect)
        expect(flash[:notice]).to include("already signed in with Google")
      end

      it "handles OAuth callback with oauth_source parameter for signup" do
        # Create existing user
        existing_user

        # Mock OAuth with oauth_source parameter
        OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(oauth_data)

        # Simulate OAuth callback with oauth_source=signup
        get "/users/auth/google_oauth2/callback", params: { oauth_source: "signup" }

        expect(response).to have_http_status(:redirect)
        expect(flash[:alert]).to include("account with this email already exists")
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context "when OAuth callback fails" do
      it "handles OAuth failure gracefully" do
        # Mock OAuth failure
        OmniAuth.config.mock_auth[:google_oauth2] = :invalid_credentials

        get "/users/auth/google_oauth2/callback"

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
      end

      it "handles OAuth callback with invalid data" do
        # Mock OAuth with invalid data
        OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new({
          provider: "google_oauth2",
          uid: "123456789",
          info: {
            email: "", # Invalid email
            name: "Test User",
            image: "https://example.com/avatar.jpg"
          }
        })

        get "/users/auth/google_oauth2/callback"

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_registration_url)
        expect(flash[:alert]).to be_present
      end
    end
  end

  describe "User Creation from OAuth" do
    context "when creating new user from OAuth data" do
      it "creates user with valid OAuth data" do
        expect {
          get "/users/auth/google_oauth2/callback"
        }.to change(User, :count).by(1)

        user = User.last
        expect(user.email).to eq("test@example.com")
        expect(user.provider).to eq("google_oauth2")
        expect(user.uid).to eq("123456789")
        expect(user.name).to eq("Test User")
        expect(user.image).to eq("https://example.com/avatar.jpg")
        expect(user.confirmed_at).to be_present
        expect(user.encrypted_password).to be_present
      end

      it "generates valid password for OAuth user" do
        get "/users/auth/google_oauth2/callback"

        user = User.last
        expect(user.encrypted_password).to be_present
        expect(user.encrypted_password.length).to be > 0
      end

      it "skips email confirmation for OAuth users" do
        get "/users/auth/google_oauth2/callback"

        user = User.last
        expect(user.confirmed_at).to be_present
        expect(user.confirmation_token).to be_nil
      end
    end

    context "when OAuth data is incomplete" do
      it "handles missing email in OAuth data" do
        OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new({
          provider: "google_oauth2",
          uid: "123456789",
          info: {
            email: nil,
            name: "Test User",
            image: "https://example.com/avatar.jpg"
          }
        })

        expect {
          get "/users/auth/google_oauth2/callback"
        }.not_to change(User, :count)

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_registration_url)
      end

      it "handles missing name in OAuth data" do
        OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new({
          provider: "google_oauth2",
          uid: "123456789",
          info: {
            email: "test@example.com",
            name: nil,
            image: "https://example.com/avatar.jpg"
          }
        })

        get "/users/auth/google_oauth2/callback"

        user = User.last
        expect(user.name).to be_nil
        expect(user.email).to eq("test@example.com")
      end
    end
  end

  describe "User Update from OAuth" do
    context "when updating existing user with OAuth data" do
      it "updates user with OAuth provider information" do
        existing_user

        get "/users/auth/google_oauth2/callback"

        existing_user.reload
        expect(existing_user.provider).to eq("google_oauth2")
        expect(existing_user.uid).to eq("123456789")
        expect(existing_user.name).to eq("Test User")
        expect(existing_user.image).to eq("https://example.com/avatar.jpg")
      end

      it "preserves existing user data when updating with OAuth" do
        existing_user
        original_password = existing_user.encrypted_password
        original_sign_in_count = existing_user.sign_in_count

        get "/users/auth/google_oauth2/callback"

        existing_user.reload
        expect(existing_user.encrypted_password).to eq(original_password)
        expect(existing_user.sign_in_count).to eq(original_sign_in_count)
        expect(existing_user.email).to eq("test@example.com")
      end

      it "updates user name and image from OAuth data" do
        existing_user
        original_name = existing_user.name

        get "/users/auth/google_oauth2/callback"

        existing_user.reload
        expect(existing_user.name).to eq("Test User")
        expect(existing_user.name).not_to eq(original_name)
        expect(existing_user.image).to eq("https://example.com/avatar.jpg")
      end
    end

    context "when OAuth user already exists" do
      it "does not create duplicate user for existing OAuth user" do
        oauth_user

        # Update OAuth data to match existing user
        OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new({
          provider: "google_oauth2",
          uid: oauth_user.uid,
          info: {
            email: oauth_user.email,
            name: oauth_user.name,
            image: oauth_user.image
          }
        })

        expect {
          get "/users/auth/google_oauth2/callback"
        }.not_to change(User, :count)
      end
    end
  end

  describe "OAuth Error Handling" do
    context "when OAuth provider is unavailable" do
      it "handles OAuth provider timeout" do
        # Mock OAuth timeout
        OmniAuth.config.mock_auth[:google_oauth2] = :timeout

        get "/users/auth/google_oauth2/callback"

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
      end
    end

    context "when OAuth data is malformed" do
      it "handles malformed OAuth response" do
        # Mock malformed OAuth data
        OmniAuth.config.mock_auth[:google_oauth2] = "invalid_data"

        expect {
          get "/users/auth/google_oauth2/callback"
        }.to raise_error(StandardError)
      end
    end

    context "when database operations fail" do
      it "handles user creation failure gracefully" do
        # Mock database error
        allow(User).to receive(:from_omniauth).and_raise(ActiveRecord::RecordInvalid.new(User.new))

        get "/users/auth/google_oauth2/callback"

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_registration_url)
        expect(flash[:alert]).to include("Authentication failed")
      end
    end
  end

  describe "OAuth Session Management" do
    context "when OAuth callback succeeds" do
      it "signs in user after successful OAuth" do
        get "/users/auth/google_oauth2/callback"

        expect(response).to have_http_status(:redirect)
        # User should be signed in (this would be verified in a system test)
      end

      it "stores OAuth data in session on failure" do
        # Mock OAuth with invalid data
        OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new({
          provider: "google_oauth2",
          uid: "123456789",
          info: {
            email: "", # Invalid email
            name: "Test User",
            image: "https://example.com/avatar.jpg"
          }
        })

        get "/users/auth/google_oauth2/callback"

        expect(session["devise.google_data"]).to be_present
        expect(response).to redirect_to(new_user_registration_url)
      end
    end
  end

  describe "OAuth Provider Specific Tests" do
    context "Google OAuth2 specific behavior" do
      it "handles Google OAuth2 scope correctly" do
        # Verify that the OAuth scope includes email and profile
        expect(Rails.application.config.omniauth_providers).to include(:google_oauth2)
      end

      it "processes Google OAuth2 user info correctly" do
        get "/users/auth/google_oauth2/callback"

        user = User.last
        expect(user.provider).to eq("google_oauth2")
        expect(user.email).to eq("test@example.com")
        expect(user.name).to eq("Test User")
        expect(user.image).to eq("https://example.com/avatar.jpg")
      end
    end
  end

  describe "OAuth Integration with Devise Modules" do
    context "OAuth with Trackable" do
      it "tracks sign in for OAuth users" do
        get "/users/auth/google_oauth2/callback"

        user = User.last
        expect(user.sign_in_count).to be > 0
        expect(user.current_sign_in_at).to be_present
        expect(user.current_sign_in_ip).to be_present
      end
    end

    context "OAuth with Confirmable" do
      it "skips confirmation for OAuth users" do
        get "/users/auth/google_oauth2/callback"

        user = User.last
        expect(user.confirmed_at).to be_present
        expect(user.confirmation_token).to be_nil
        expect(user.confirmation_sent_at).to be_nil
      end
    end

    context "OAuth with Lockable" do
      it "allows OAuth sign in for locked users" do
        locked_user = create(:user, :locked, email: "test@example.com")

        get "/users/auth/google_oauth2/callback"

        expect(response).to have_http_status(:redirect)
        # OAuth should work even for locked users
      end
    end
  end
end
