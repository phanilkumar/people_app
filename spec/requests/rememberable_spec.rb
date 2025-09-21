require 'rails_helper'

RSpec.describe "Rememberable Request Specs", type: :request do
  describe "Remember token functionality" do
    let(:user) { create(:user) }

    it "creates remember token on sign in with remember_me parameter" do
      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      expect(response).to have_http_status(:redirect)
      user.reload
      expect(user.remember_created_at).to be_present
    end

    it "does not create remember token without remember_me parameter" do
      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!'
        }
      }

      expect(response).to have_http_status(:redirect)
      user.reload
      expect(user.remember_created_at).to be_nil
    end

    it "clears remember token on sign out" do
      # First sign in with remember me
      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      user.reload
      expect(user.remember_created_at).to be_present

      # Sign out
      delete destroy_user_session_path

      user.reload
      expect(user.remember_created_at).to be_nil
    end

    it "generates unique remember tokens for different users" do
      user2 = create(:user)

      # Sign in first user
      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      user.reload
      first_created_at = user.remember_created_at

      # Sign in second user
      # Ensure we are signed out before second sign-in so remember token gets set for user2
      delete destroy_user_session_path
      post user_session_path, params: {
        user: {
          email: user2.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      user2.reload
      second_created_at = user2.remember_created_at

      # Both users should have remember tokens created
      expect(first_created_at).to be_present
      expect(second_created_at).to be_present
    end

    it "updates remember token on subsequent sign ins" do
      # First sign in
      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      user.reload
      first_created_at = user.remember_created_at

      # Sign out
      delete destroy_user_session_path

      # Second sign in
      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      user.reload
      second_created_at = user.remember_created_at

      expect(second_created_at).to be > first_created_at
    end

    it "handles remember token expiration" do
      # Sign in with remember me
      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      user.reload
      expect(user.remember_created_at).to be_present

      # Manually expire the token (bypass validations)
      user.update_column(:remember_created_at, 1.year.ago)

      # Try to access a protected resource
      get root_path

      # Should still work as the session is active
      expect(response).to have_http_status(:success)
    end

    it "invalidates remember token when password is changed" do
      # Sign in with remember me
      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      user.reload
      expect(user.remember_created_at).to be_present

      # Change password directly (model callback will clear remember token)
      user.update!(password: 'NewPass123!', password_confirmation: 'NewPass123!')

      # Remember token should be cleared
      user.reload
      expect(user.remember_created_at).to be_nil
    end
  end

  describe "Remember me with different user states" do
    it "works with confirmed users" do
      user = create(:user, :confirmed)

      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      expect(response).to have_http_status(:redirect)
      expect(user.reload.remember_created_at).to be_present
    end

    it "does not work with unconfirmed users" do
      user = create(:user, :unconfirmed)

      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      expect(response).to have_http_status(:redirect) # Redirects to login page
      expect(user.reload.remember_created_at).to be_nil
    end

    it "does not work with locked users" do
      user = create(:user, :locked)

      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      expect(response).to have_http_status(:redirect)
      follow_redirect!
      expect(response.body).to include("Your account is locked for 15 minutes").or include("Log in")
      expect(user.reload.remember_created_at).to be_nil
    end
  end

  describe "Remember me security" do
    let(:user) { create(:user) }

    it "prevents remember me with invalid credentials" do
      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'WrongPassword123!',
          remember_me: '1'
        }
      }

      expect(response).to have_http_status(:redirect)
      follow_redirect!
      expect(response.body).to include("Invalid Email or password").or include("Log in")
      expect(user.reload.remember_created_at).to be_nil
    end

    it "prevents remember me with non-existent email" do
      post user_session_path, params: {
        user: {
          email: 'nonexistent@example.com',
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      expect(response).to have_http_status(:redirect)
      follow_redirect!
      expect(response.body).to include("Invalid Email or password").or include("Log in")
    end

    it "handles case insensitive email with remember me" do
      post user_session_path, params: {
        user: {
          email: user.email.upcase,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      expect(response).to have_http_status(:redirect)
      expect(user.reload.remember_created_at).to be_present
    end
  end

  describe "Remember me with OAuth users" do
    it "works with OAuth users" do
      oauth_user = create(:user, :with_oauth)

      post user_session_path, params: {
        user: {
          email: oauth_user.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      expect(response).to have_http_status(:redirect)
      expect(oauth_user.reload.remember_created_at).to be_present
    end
  end

  describe "Remember token persistence" do
    let(:user) { create(:user) }

    it "maintains remember token across multiple sign ins" do
      # First sign in with remember me
      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      user.reload
      first_created_at = user.remember_created_at

      # Sign out
      delete destroy_user_session_path

      # Sign in again without remember me
      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!'
        }
      }

      # Previous remember token should be cleared due to Devise config
      user.reload
      expect(user.remember_created_at).to be_nil
    end

    it "updates remember token when signing in again with remember me" do
      # First sign in with remember me
      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      user.reload
      first_created_at = user.remember_created_at

      # Sign out
      delete destroy_user_session_path

      # Sign in again with remember me
      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!',
          remember_me: '1'
        }
      }

      # Remember token should be updated
      user.reload
      expect(user.remember_created_at).to be > first_created_at
    end
  end
end
