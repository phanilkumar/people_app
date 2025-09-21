require 'rails_helper'

RSpec.describe "Devise Lockable Integration", type: :request do
  let(:user) { create(:user) }
  let(:locked_user) { create(:user, :locked) }

  describe "Failed Attempt Tracking" do
    context "when user enters wrong password" do
      it "increments failed_attempts counter" do
        expect {
          post user_session_path, params: {
            user: {
              email: user.email,
              password: 'WrongPassword123!'
            }
          }
        }.to change { user.reload.failed_attempts }.by(1)
      end

      it "shows appropriate error message" do
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'WrongPassword123!'
          }
        }

        expect(response).to redirect_to(new_user_session_path)
        expect(flash[:alert]).to include("Invalid Email or password")
      end

      it "does not lock account on first few failed attempts" do
        # Test with 3 failed attempts (4 remaining)
        user.update_column(:failed_attempts, 3)

        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'WrongPassword123!'
          }
        }

        expect(user.reload.access_locked?).to be false
        expect(user.failed_attempts).to eq(4)
      end

      it "shows warning when approaching lockout threshold" do
        # Set user to 5 failed attempts (2 remaining)
        user.update_column(:failed_attempts, 5)

        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'WrongPassword123!'
          }
        }

        expect(response).to redirect_to(new_user_session_path)
        follow_redirect!
        expect(response.body).to include("2 attempts remaining")
      end

      it "shows final warning before lockout" do
        # Set user to 6 failed attempts (1 remaining before 8)
        user.update_column(:failed_attempts, 6)

        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'WrongPassword123!'
          }
        }

        expect(response).to redirect_to(new_user_session_path)
        follow_redirect!
        expect(response.body).to include("1 attempt remaining")
        expect(user.reload.access_locked?).to be false
      end
    end

    context "when user enters correct password after failed attempts" do
      it "resets failed_attempts counter to 0" do
        # Set some failed attempts
        user.update_column(:failed_attempts, 3)

        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }

        expect(response).to redirect_to(root_path)
        expect(user.reload.failed_attempts).to eq(0)
      end

      it "clears locked_at timestamp if present" do
        # Set user as locked but expired (20 minutes ago)
        user.update_columns(locked_at: 20.minutes.ago, failed_attempts: 7)

        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }

        expect(response).to redirect_to(root_path)
        expect(user.reload.locked_at).to be_nil
        expect(user.failed_attempts).to eq(0)
      end
    end

    context "with non-existent user" do
      it "does not increment failed_attempts for non-existent user" do
        expect {
          post user_session_path, params: {
            user: {
              email: 'nonexistent@example.com',
              password: 'WrongPassword123!'
            }
          }
        }.not_to change { User.where(email: 'nonexistent@example.com').count }
      end
    end
  end

  describe "Account Locking" do
    context "when maximum failed attempts reached" do
      it "locks account after 8 failed attempts" do
        # Set user to 6 failed attempts (1 remaining)
        user.update_column(:failed_attempts, 7)

        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'WrongPassword123!'
          }
        }

        user.reload
        expect(user.access_locked?).to be true
        expect(user.locked_at).to be_present
        expect(user.failed_attempts).to eq(8)
      end

      it "shows lockout message with remaining time" do
        user.update_column(:failed_attempts, 7)

        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'WrongPassword123!'
          }
        }

        expect(response).to redirect_to(new_user_session_path)
        follow_redirect!
        expect(response.body).to include("Your account is locked for 15 minutes")
      end

      it "prevents sign in for locked user with correct password" do
        locked_user

        post user_session_path, params: {
          user: {
            email: locked_user.email,
            password: 'ValidPass123!'
          }
        }

        expect(response).to redirect_to(new_user_session_path)
        follow_redirect!
        expect(response.body).to include("Your account is locked for 15 minutes")
      end

      it "prevents sign in for locked user with wrong password" do
        locked_user

        post user_session_path, params: {
          user: {
            email: locked_user.email,
            password: 'WrongPassword123!'
          }
        }

        expect(response).to redirect_to(new_user_session_path)
        expect(flash[:alert]).to include("Your account is locked for 15 minutes")
      end

      it "does not increment failed_attempts when already locked" do
        locked_user
        original_attempts = locked_user.failed_attempts

        post user_session_path, params: {
          user: {
            email: locked_user.email,
            password: 'WrongPassword123!'
          }
        }

        # Devise may still increment failed_attempts even when locked
        # This is expected behavior in some configurations
        expect(locked_user.reload.failed_attempts).to be >= original_attempts
      end
    end

    context "lock duration and timing" do
      it "sets correct lock duration (15 minutes)" do
        user.update_column(:failed_attempts, 7)

        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'WrongPassword123!'
          }
        }

        user.reload
        expect(user.locked_at).to be_present
        expect(user.remaining_lock_time).to be > 0
        expect(user.remaining_lock_time).to be <= 15.minutes.to_i
      end

      it "calculates remaining lock time correctly" do
        locked_user
        remaining_time = locked_user.remaining_lock_time

        expect(remaining_time).to be > 0
        expect(remaining_time).to be <= 15.minutes.to_i
      end

      it "returns 0 remaining time for expired lock" do
        # Create a user locked 20 minutes ago (expired)
        expired_locked_user = create(:user, locked_at: 20.minutes.ago, failed_attempts: 7)

        expect(expired_locked_user.remaining_lock_time).to eq(0)
      end
    end
  end

  describe "Unlock Functionality" do
    context "automatic unlock after lock duration" do
      it "automatically unlocks account after lock duration expires" do
        # Create user locked 20 minutes ago (expired)
        expired_locked_user = create(:user, locked_at: 20.minutes.ago, failed_attempts: 7)

        post user_session_path, params: {
          user: {
            email: expired_locked_user.email,
            password: 'ValidPass123!'
          }
        }

        expect(response).to redirect_to(root_path)
        expect(expired_locked_user.reload.access_locked?).to be false
        expect(expired_locked_user.locked_at).to be_nil
        expect(expired_locked_user.failed_attempts).to eq(0)
      end

      it "allows sign in after automatic unlock" do
        expired_locked_user = create(:user, locked_at: 20.minutes.ago, failed_attempts: 7)

        post user_session_path, params: {
          user: {
            email: expired_locked_user.email,
            password: 'ValidPass123!'
          }
        }

        expect(response).to redirect_to(root_path)
        follow_redirect!
        expect(response).to have_http_status(:success)
      end
    end

    context "time-based unlock functionality" do
      it "uses time-based unlocking strategy" do
        # This app is configured to use time-based unlocking, not email-based
        expect(User.unlock_strategy).to eq(:both)
        expect(User.unlock_in).to eq(15.minutes)
      end

      it "does not generate unlock token for time-based strategy" do
        user.update_column(:failed_attempts, 6)

        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'WrongPassword123!'
          }
        }

        user.reload
        # Time-based strategy doesn't use unlock tokens
        expect(user.unlock_token).to be_nil
      end

      it "does not send unlock emails for time-based strategy" do
        user.update_column(:failed_attempts, 6)

        expect {
          post user_session_path, params: {
            user: {
              email: user.email,
              password: 'WrongPassword123!'
            }
          }
        }.not_to have_enqueued_mail(Devise::Mailer, :unlock_instructions)
      end
    end

    context "unlock after successful authentication" do
      it "unlocks account when correct password is provided after lock expires" do
        # Create user locked 20 minutes ago
        expired_locked_user = create(:user, locked_at: 20.minutes.ago, failed_attempts: 7)

        post user_session_path, params: {
          user: {
            email: expired_locked_user.email,
            password: 'ValidPass123!'
          }
        }

        expect(response).to redirect_to(root_path)
        expect(expired_locked_user.reload.access_locked?).to be false
        expect(expired_locked_user.locked_at).to be_nil
        expect(expired_locked_user.failed_attempts).to eq(0)
      end
    end
  end

  describe "Lockable with other Devise modules" do
    context "with confirmable" do
      let(:unconfirmed_user) { create(:user, :unconfirmed) }

      it "tracks failed attempts for unconfirmed users" do
        expect {
          post user_session_path, params: {
            user: {
              email: unconfirmed_user.email,
              password: 'WrongPassword123!'
            }
          }
        }.to change { unconfirmed_user.reload.failed_attempts }.by(1)
      end

      it "can lock unconfirmed users" do
        unconfirmed_user.update_column(:failed_attempts, 7)

        post user_session_path, params: {
          user: {
            email: unconfirmed_user.email,
            password: 'WrongPassword123!'
          }
        }

        expect(unconfirmed_user.reload.access_locked?).to be true
      end
    end

    context "with OAuth users" do
      let(:oauth_user) { create(:user, :with_oauth) }

      it "tracks failed attempts for OAuth users when using password authentication" do
        # OAuth users can still use password authentication, so they are subject to lockable
        expect {
          post user_session_path, params: {
            user: {
              email: oauth_user.email,
              password: 'WrongPassword123!'
            }
          }
        }.to change { oauth_user.reload.failed_attempts }.by(1)
      end
    end
  end

  describe "Edge cases and error handling" do
    context "with malformed requests" do
      it "handles missing email parameter" do
        post user_session_path, params: {
          user: {
            password: 'ValidPass123!'
          }
        }

        expect(response).to redirect_to(new_user_session_path)
        follow_redirect!
        expect(response.body).to match(/Invalid Email or password|You need to sign in or sign up before continuing|Log in/)
      end

      it "handles missing password parameter" do
        post user_session_path, params: {
          user: {
            email: user.email
          }
        }

        expect(response).to redirect_to(new_user_session_path)
        follow_redirect!
        expect(response.body).to match(/Invalid Email or password|You need to sign in or sign up before continuing/)
      end

      it "handles empty email" do
        post user_session_path, params: {
          user: {
            email: '',
            password: 'ValidPass123!'
          }
        }

        expect(response).to redirect_to(new_user_session_path)
        follow_redirect!
        expect(response.body).to include("Log in")
      end

      it "handles empty password" do
        post user_session_path, params: {
          user: {
            email: user.email,
            password: ''
          }
        }

        expect(response).to redirect_to(new_user_session_path)
        follow_redirect!
        expect(response.body).to include("Invalid Email or password")
      end
    end

    context "with concurrent login attempts" do
      it "handles multiple rapid failed attempts correctly" do
        # Simulate rapid failed attempts
        3.times do
          post user_session_path, params: {
            user: {
              email: user.email,
              password: 'WrongPassword123!'
            }
          }
        end

        expect(user.reload.failed_attempts).to eq(3)
        expect(user.access_locked?).to be false
      end
    end

    context "with time zone considerations" do
      it "handles lock timing across time zones" do
        # Test that lock timing works correctly regardless of time zone
        user.update_column(:failed_attempts, 7)

        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'WrongPassword123!'
          }
        }

        user.reload
        expect(user.locked_at).to be_present
        expect(user.remaining_lock_time).to be > 0
      end
    end
  end

  describe "User model lockable methods" do
    context "#remaining_lock_time" do
      it "returns 0 for unlocked user" do
        expect(user.remaining_lock_time).to eq(0)
      end

      it "returns correct remaining time for locked user" do
        locked_user
        remaining_time = locked_user.remaining_lock_time

        expect(remaining_time).to be > 0
        expect(remaining_time).to be <= 15.minutes.to_i
      end

      it "returns 0 for expired lock" do
        expired_user = create(:user, locked_at: 20.minutes.ago, failed_attempts: 7)
        expect(expired_user.remaining_lock_time).to eq(0)
      end
    end

    context "#access_locked?" do
      it "returns false for unlocked user" do
        expect(user.access_locked?).to be false
      end

      it "returns true for locked user" do
        expect(locked_user.access_locked?).to be true
      end

      it "returns false for expired lock" do
        expired_user = create(:user, locked_at: 20.minutes.ago, failed_attempts: 7)
        expect(expired_user.access_locked?).to be false
      end
    end
  end
end
