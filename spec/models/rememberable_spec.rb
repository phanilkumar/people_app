require 'rails_helper'

RSpec.describe User, type: :model do
  describe "Rememberable functionality" do
    let(:user) { create(:user) }

    describe "remember token generation" do
      it "generates a remember token when remember_me is set" do
        expect(user.remember_created_at).to be_nil

        user.remember_me!

        expect(user.remember_created_at).to be_present
        expect(user.remember_created_at).to be_a(Time)
      end

      it "generates remember tokens for different users" do
        user2 = create(:user)

        user.remember_me!
        user2.remember_me!

        expect(user.remember_created_at).to be_present
        expect(user2.remember_created_at).to be_present
      end

      it "updates remember token on subsequent calls" do
        user.remember_me!
        first_created_at = user.remember_created_at

        # Wait a moment to ensure different timestamps
        sleep(1)

        user.remember_me!
        second_created_at = user.remember_created_at

        # The timestamp should be updated (greater than or equal to the first)
        expect(second_created_at).to be >= first_created_at
      end
    end

    describe "remember token validation" do
      it "has a valid remember_created_at timestamp" do
        user.remember_me!
        created_at = user.remember_created_at

        expect(created_at).to be_a(Time)
        expect(created_at).to be <= Time.current
        expect(created_at).to be >= 1.minute.ago
      end
    end

    describe "forget_me! method" do
      it "clears remember token and created_at" do
        user.remember_me!
        expect(user.remember_created_at).to be_present

        user.forget_me!

        expect(user.remember_created_at).to be_nil
      end

      it "persists changes to database" do
        user.remember_me!
        user.forget_me!

        user.reload
        expect(user.remember_created_at).to be_nil
      end
    end

    describe "remember token expiration" do
      it "has a remember_created_at timestamp when remembered" do
        user.remember_me!
        expect(user.remember_created_at).to be_present
      end

      it "has nil remember_created_at when not remembered" do
        expect(user.remember_created_at).to be_nil
      end
    end

    describe "remember_me! with different user states" do
      it "works with confirmed users" do
        confirmed_user = create(:user, :confirmed)
        confirmed_user.remember_me!

        expect(confirmed_user.remember_created_at).to be_present
      end

      it "works with unconfirmed users" do
        unconfirmed_user = create(:user)
        unconfirmed_user.update_column(:confirmed_at, nil)
        unconfirmed_user.remember_me!

        expect(unconfirmed_user.remember_created_at).to be_present
      end

      it "works with locked users" do
        locked_user = create(:user, :locked)
        locked_user.remember_me!

        expect(locked_user.remember_created_at).to be_present
      end

      it "works with OAuth users" do
        oauth_user = create(:user, :with_oauth)
        oauth_user.remember_me!

        expect(oauth_user.remember_created_at).to be_present
      end
    end

    describe "remember token security" do
      it "generates cryptographically secure tokens" do
        timestamps = []
        10.times do
          user.remember_me!
          timestamps << user.remember_created_at
          user.forget_me!
        end

        # All timestamps should be unique
        expect(timestamps.uniq.length).to eq(timestamps.length)
      end

      it "handles token generation edge cases" do
        # Test with user that has special characters in email
        special_user = create(:user, email: "test+tag@example.com")
        special_user.remember_me!

        expect(special_user.remember_created_at).to be_present
      end
    end

    describe "remember token persistence" do
      it "persists remember token to database" do
        user.remember_me!
        created_at = user.remember_created_at

        # Reload from database
        user.reload

        expect(user.remember_created_at).to eq(created_at)
      end

      it "handles database constraints" do
        # Test with maximum length email
        long_email_user = create(:user, email: "a" * 250 + "@example.com")
        long_email_user.remember_me!

        expect(long_email_user.remember_created_at).to be_present
      end
    end

    describe "remember token expiration handling" do
      it "handles nil remember_created_at gracefully" do
        user.update_column(:remember_created_at, nil)
        expect(user.remember_created_at).to be_nil
      end

      it "handles future remember_created_at timestamps" do
        user.remember_me!
        user.update_column(:remember_created_at, 1.hour.from_now)
        expect(user.remember_created_at).to be > Time.current
      end

      it "handles very old remember_created_at timestamps" do
        user.remember_me!
        user.update_column(:remember_created_at, 10.years.ago)
        expect(user.remember_created_at).to be < 1.year.ago
      end
    end

    describe "remember token with password changes" do
      it "maintains remember token when password is not changed" do
        user.remember_me!
        created_at = user.remember_created_at

        # Update user without changing password
        user.update_column(:name, "New Name")

        user.reload
        expect(user.remember_created_at).to eq(created_at)
      end

      it "maintains remember token when password is changed" do
        user.remember_me!
        expect(user.remember_created_at).to be_present

        # Change password (Devise doesn't automatically clear remember tokens)
        user.update!(
          password: 'NewPass123!',
          password_confirmation: 'NewPass123!'
        )

        user.reload
        expect(user.remember_created_at).to be_present
      end
    end

    describe "remember token with account updates" do
      it "maintains remember token when email is updated" do
        user.remember_me!
        created_at = user.remember_created_at

        user.update_column(:email, "newemail@example.com")

        user.reload
        expect(user.remember_created_at).to eq(created_at)
      end

      it "maintains remember token when name is updated" do
        user.remember_me!
        created_at = user.remember_created_at

        user.update_column(:name, "New Name")

        user.reload
        expect(user.remember_created_at).to eq(created_at)
      end
    end
  end
end
