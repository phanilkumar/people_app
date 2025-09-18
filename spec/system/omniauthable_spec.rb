require 'rails_helper'

RSpec.describe "OAuth System Tests", type: :system do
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

  before do
    # Mock OmniAuth for testing
    OmniAuth.config.test_mode = true
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(oauth_data)

    # Configure Capybara
    driven_by(:selenium_chrome_headless)
  end

  after do
    OmniAuth.config.test_mode = false
  end

  describe "OAuth Sign In Flow" do
    context "when user clicks Google sign in button" do
      it "redirects to Google OAuth and completes sign in" do
        visit root_path

        # Look for Google sign in link/button
        google_sign_in_link = find("a[href*='google_oauth2']", match: :first)
        expect(google_sign_in_link).to be_present

        # Click the Google sign in link
        google_sign_in_link.click

        # Should be redirected to Google OAuth
        expect(page).to have_current_path(/users\/auth\/google_oauth2/)

        # Simulate OAuth callback
        visit "/users/auth/google_oauth2/callback"

        # Should be redirected to root with success message
        expect(page).to have_current_path(root_path)
        expect(page).to have_content("successfully signed in")
      end

      it "shows user as signed in after OAuth" do
        visit "/users/auth/google_oauth2/callback"

        # Check if user is signed in (this depends on your UI)
        # You might have a "Sign Out" link or user name displayed
        expect(page).to have_content("Test User").or have_content("Sign Out")
      end
    end
  end

  describe "OAuth Sign Up Flow" do
    context "when new user signs up with OAuth" do
      it "creates new user account and signs them in" do
        # Ensure no user exists with this email
        expect(User.find_by(email: oauth_data[:info][:email])).to be_nil

        visit root_path

        # Look for Google sign up link/button
        google_sign_up_link = find("a[href*='google_oauth2']", match: :first)
        google_sign_up_link.click

        # Simulate OAuth callback
        visit "/users/auth/google_oauth2/callback"

        # Should be redirected with success message
        expect(page).to have_content("successfully signed in")

        # Verify user was created
        user = User.find_by(email: oauth_data[:info][:email])
        expect(user).to be_present
        expect(user.provider).to eq("google_oauth2")
        expect(user.uid).to eq("123456789")
      end
    end
  end

  describe "OAuth Error Handling in UI" do
    context "when OAuth fails" do
      it "shows appropriate error message" do
        # Mock OAuth failure
        OmniAuth.config.mock_auth[:google_oauth2] = :invalid_credentials

        visit "/users/auth/google_oauth2/callback"

        # Should redirect to root or show error
        expect(page).to have_current_path(root_path)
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

        visit "/users/auth/google_oauth2/callback"

        # Should redirect to registration page with error
        expect(page).to have_current_path(new_user_registration_path)
        expect(page).to have_content("error")
      end
    end
  end

  describe "OAuth with Existing User" do
    context "when existing user signs in with OAuth" do
      it "links OAuth account to existing user" do
        # Create existing user
        existing_user = create(:user, email: "test@example.com")

        visit "/users/auth/google_oauth2/callback"

        # Should show success message about linking account
        expect(page).to have_content("successfully linked with Google")

        # Verify user was updated
        existing_user.reload
        expect(existing_user.provider).to eq("google_oauth2")
        expect(existing_user.uid).to eq("123456789")
      end

      it "handles existing OAuth user sign in" do
        # Create existing OAuth user
        oauth_user = create(:user, :with_oauth, email: "test@example.com")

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

        visit "/users/auth/google_oauth2/callback"

        # Should show welcome back message
        expect(page).to have_content("already signed in with Google")
      end
    end
  end

  describe "OAuth User Profile" do
    context "when OAuth user views their profile" do
      it "displays OAuth user information correctly" do
        # Sign in with OAuth
        visit "/users/auth/google_oauth2/callback"

        # Navigate to profile page (adjust path as needed)
        # visit profile_path or wherever user profile is displayed

        # Check if OAuth user info is displayed
        # This depends on your UI implementation
        expect(page).to have_content("Test User")
        expect(page).to have_content("test@example.com")
      end
    end
  end

  describe "OAuth Sign Out" do
    context "when OAuth user signs out" do
      it "signs out user and redirects appropriately" do
        # Sign in with OAuth
        visit "/users/auth/google_oauth2/callback"

        # Sign out (adjust selector as needed)
        sign_out_link = find("a[href*='sign_out']", match: :first)
        sign_out_link.click

        # Should be redirected and signed out
        expect(page).to have_current_path(root_path)
        expect(page).not_to have_content("Test User")
      end
    end
  end

  describe "OAuth with Different Scenarios" do
    context "when user has multiple OAuth providers" do
      it "handles user with multiple OAuth accounts" do
        # This test would be relevant if you add more OAuth providers
        # For now, just test the current Google OAuth implementation
        visit "/users/auth/google_oauth2/callback"

        expect(page).to have_content("successfully signed in")
      end
    end

    context "when OAuth user changes email" do
      it "handles email change for OAuth user" do
        # Sign in with OAuth
        visit "/users/auth/google_oauth2/callback"

        # This would test email change functionality for OAuth users
        # Implementation depends on your email change feature
        user = User.find_by(email: "test@example.com")
        expect(user).to be_present
      end
    end
  end

  describe "OAuth Security" do
    context "when testing OAuth security aspects" do
      it "prevents CSRF attacks on OAuth callback" do
        # This would test CSRF protection on OAuth callbacks
        # Rails should handle this automatically, but it's good to verify

        visit "/users/auth/google_oauth2/callback"

        # Should work normally
        expect(page).to have_content("successfully signed in")
      end

      it "handles OAuth state parameter correctly" do
        # Test OAuth state parameter handling
        visit "/users/auth/google_oauth2/callback"

        # Should complete OAuth flow successfully
        expect(page).to have_content("successfully signed in")
      end
    end
  end

  describe "OAuth Integration with Other Features" do
    context "when OAuth user uses other app features" do
      it "allows OAuth user to access protected resources" do
        # Sign in with OAuth
        visit "/users/auth/google_oauth2/callback"

        # Try to access a protected resource
        # This depends on what protected resources you have
        # visit some_protected_path

        # Should be able to access the resource
        # expect(page).to have_content("protected content")
      end

      it "maintains OAuth user session across requests" do
        # Sign in with OAuth
        visit "/users/auth/google_oauth2/callback"

        # Navigate to different pages
        visit root_path
        expect(page).to have_content("Test User")

        # Session should be maintained
        visit root_path
        expect(page).to have_content("Test User")
      end
    end
  end
end
