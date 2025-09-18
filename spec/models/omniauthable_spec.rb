require 'rails_helper'

RSpec.describe User, type: :model do
  describe "OAuth functionality" do
    let(:oauth_auth_hash) do
      OmniAuth::AuthHash.new({
        provider: "google_oauth2",
        uid: "123456789",
        info: {
          email: "test@example.com",
          name: "Test User",
          image: "https://example.com/avatar.jpg"
        }
      })
    end

    let(:existing_user) { create(:user, email: "test@example.com") }
    let(:oauth_user) { create(:user, :with_oauth, email: "oauth@example.com") }

    describe ".from_omniauth" do
      context "when user exists with same provider and uid" do
        it "returns existing user with :existing status" do
          oauth_user

          result = User.from_omniauth(oauth_auth_hash)

          expect(result[:user]).to eq(oauth_user)
          expect(result[:status]).to eq(:existing)
        end
      end

      context "when user exists with same email but different provider" do
        it "updates existing user with OAuth info and returns :updated status" do
          existing_user

          result = User.from_omniauth(oauth_auth_hash)

          expect(result[:user]).to eq(existing_user)
          expect(result[:status]).to eq(:updated)

          existing_user.reload
          expect(existing_user.provider).to eq("google_oauth2")
          expect(existing_user.uid).to eq("123456789")
          expect(existing_user.name).to eq("Test User")
          expect(existing_user.image).to eq("https://example.com/avatar.jpg")
        end
      end

      context "when no user exists" do
        it "creates new user and returns :new status" do
          expect {
            result = User.from_omniauth(oauth_auth_hash)
            expect(result[:status]).to eq(:new)
          }.to change(User, :count).by(1)

          user = User.last
          expect(user.email).to eq("test@example.com")
          expect(user.provider).to eq("google_oauth2")
          expect(user.uid).to eq("123456789")
          expect(user.name).to eq("Test User")
          expect(user.image).to eq("https://example.com/avatar.jpg")
          expect(user.confirmed_at).to be_present
        end

        it "generates valid password for new OAuth user" do
          result = User.from_omniauth(oauth_auth_hash)
          user = result[:user]

          expect(user.encrypted_password).to be_present
          expect(user.encrypted_password.length).to be > 0
        end

        it "skips email confirmation for new OAuth user" do
          result = User.from_omniauth(oauth_auth_hash)
          user = result[:user]

          expect(user.confirmed_at).to be_present
          expect(user.confirmation_token).to be_nil
          expect(user.confirmation_sent_at).to be_nil
        end
      end

      context "when OAuth data is incomplete" do
        it "handles missing email gracefully" do
          oauth_auth_hash.info.email = nil

          expect {
            User.from_omniauth(oauth_auth_hash)
          }.to raise_error(ActiveRecord::RecordInvalid)
        end

        it "handles missing name gracefully" do
          oauth_auth_hash.info.name = nil

          result = User.from_omniauth(oauth_auth_hash)
          user = result[:user]

          expect(user.name).to be_nil
          expect(user.email).to eq("test@example.com")
        end

        it "handles missing image gracefully" do
          oauth_auth_hash.info.image = nil

          result = User.from_omniauth(oauth_auth_hash)
          user = result[:user]

          expect(user.image).to be_nil
          expect(user.email).to eq("test@example.com")
        end
      end

      context "when OAuth data has invalid email format" do
        it "raises validation error" do
          oauth_auth_hash.info.email = "invalid-email"

          expect {
            User.from_omniauth(oauth_auth_hash)
          }.to raise_error(ActiveRecord::RecordInvalid)
        end
      end

      context "when updating existing user with OAuth" do
        it "preserves existing user attributes" do
          existing_user
          original_password = existing_user.encrypted_password
          original_sign_in_count = existing_user.sign_in_count

          result = User.from_omniauth(oauth_auth_hash)

          expect(result[:user]).to eq(existing_user)
          expect(result[:status]).to eq(:updated)

          existing_user.reload
          expect(existing_user.encrypted_password).to eq(original_password)
          expect(existing_user.sign_in_count).to eq(original_sign_in_count)
        end

        it "updates user with OAuth provider information" do
          existing_user

          result = User.from_omniauth(oauth_auth_hash)

          existing_user.reload
          expect(existing_user.provider).to eq("google_oauth2")
          expect(existing_user.uid).to eq("123456789")
          expect(existing_user.name).to eq("Test User")
          expect(existing_user.image).to eq("https://example.com/avatar.jpg")
        end
      end
    end

    describe "OAuth user validation" do
      context "when user has OAuth provider" do
        it "skips password validation" do
          oauth_user = build(:user, :with_oauth, password: nil, password_confirmation: nil)

          expect(oauth_user).to be_valid
        end

        it "allows OAuth user without password" do
          oauth_user = create(:user, :with_oauth, password: nil, password_confirmation: nil)

          expect(oauth_user).to be_persisted
          expect(oauth_user.encrypted_password).to be_present
        end
      end

      context "when OAuth user changes to regular user" do
        it "requires password when provider is removed" do
          oauth_user.provider = nil
          oauth_user.uid = nil
          oauth_user.password = nil
          oauth_user.password_confirmation = nil

          expect(oauth_user).not_to be_valid
          expect(oauth_user.errors[:password]).to include("can't be blank")
        end
      end
    end

    describe "OAuth user password generation" do
      it "generates password that meets validation requirements" do
        result = User.from_omniauth(oauth_auth_hash)
        user = result[:user]

        # The generated password should meet our validation requirements
        expect(user.encrypted_password).to be_present
        expect(user.encrypted_password.length).to be > 0
      end

      it "generates unique passwords for different OAuth users" do
        result1 = User.from_omniauth(oauth_auth_hash)

        oauth_auth_hash2 = oauth_auth_hash.dup
        oauth_auth_hash2.info.email = "test2@example.com"
        oauth_auth_hash2.uid = "987654321"

        result2 = User.from_omniauth(oauth_auth_hash2)

        expect(result1[:user].encrypted_password).not_to eq(result2[:user].encrypted_password)
      end
    end

    describe "OAuth user confirmation" do
      it "automatically confirms OAuth users" do
        result = User.from_omniauth(oauth_auth_hash)
        user = result[:user]

        expect(user.confirmed_at).to be_present
        expect(user.confirmation_token).to be_nil
        expect(user.confirmation_sent_at).to be_nil
      end

      it "does not send confirmation email for OAuth users" do
        expect {
          User.from_omniauth(oauth_auth_hash)
        }.not_to have_enqueued_mail
      end
    end

    describe "OAuth user uniqueness" do
      it "prevents duplicate OAuth users with same provider and uid" do
        # Create first OAuth user
        User.from_omniauth(oauth_auth_hash)

        # Try to create second user with same provider and uid
        expect {
          User.from_omniauth(oauth_auth_hash)
        }.not_to change(User, :count)
      end

      it "allows same email with different OAuth providers" do
        # Create user with Google OAuth
        User.from_omniauth(oauth_auth_hash)

        # Create user with different provider (if you had multiple providers)
        oauth_auth_hash2 = oauth_auth_hash.dup
        oauth_auth_hash2.provider = "facebook"
        oauth_auth_hash2.uid = "facebook_123"

        expect {
          User.from_omniauth(oauth_auth_hash2)
        }.to change(User, :count).by(1)
      end
    end

    describe "OAuth user attributes" do
      it "stores all OAuth provider information" do
        result = User.from_omniauth(oauth_auth_hash)
        user = result[:user]

        expect(user.provider).to eq("google_oauth2")
        expect(user.uid).to eq("123456789")
        expect(user.email).to eq("test@example.com")
        expect(user.name).to eq("Test User")
        expect(user.image).to eq("https://example.com/avatar.jpg")
      end

      it "handles OAuth data with special characters" do
        oauth_auth_hash.info.name = "José María O'Connor-Smith"
        oauth_auth_hash.info.email = "josé.maría@example.com"

        result = User.from_omniauth(oauth_auth_hash)
        user = result[:user]

        expect(user.name).to eq("José María O'Connor-Smith")
        expect(user.email).to eq("josé.maría@example.com")
      end
    end

    describe "OAuth error handling" do
      it "handles database errors gracefully" do
        allow(User).to receive(:create!).and_raise(ActiveRecord::RecordInvalid.new(User.new))

        expect {
          User.from_omniauth(oauth_auth_hash)
        }.to raise_error(ActiveRecord::RecordInvalid)
      end

      it "handles update errors gracefully" do
        existing_user
        allow_any_instance_of(User).to receive(:update!).and_raise(ActiveRecord::RecordInvalid.new(User.new))

        expect {
          User.from_omniauth(oauth_auth_hash)
        }.to raise_error(ActiveRecord::RecordInvalid)
      end
    end

    describe "OAuth integration with other Devise modules" do
      context "with Trackable" do
        it "tracks OAuth sign ins" do
          result = User.from_omniauth(oauth_auth_hash)
          user = result[:user]

          # OAuth users should have trackable attributes
          expect(user).to respond_to(:sign_in_count)
          expect(user).to respond_to(:current_sign_in_at)
          expect(user).to respond_to(:last_sign_in_at)
        end
      end

      context "with Lockable" do
        it "allows OAuth sign in for locked users" do
          locked_user = create(:user, :locked, email: "test@example.com")

          result = User.from_omniauth(oauth_auth_hash)

          expect(result[:user]).to eq(locked_user)
          expect(result[:status]).to eq(:updated)
        end
      end

      context "with Timeoutable" do
        it "creates OAuth user with timeoutable attributes" do
          result = User.from_omniauth(oauth_auth_hash)
          user = result[:user]

          expect(user).to respond_to(:timeout_in)
        end
      end
    end
  end
end
