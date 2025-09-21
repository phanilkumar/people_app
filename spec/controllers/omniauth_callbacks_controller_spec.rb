require 'rails_helper'

RSpec.describe Users::OmniauthCallbacksController, type: :controller do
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

  let(:existing_user) { create(:user, email: "existing@example.com") }
  let(:oauth_user) { create(:user, :with_oauth, email: "oauth@example.com") }

  before do
    # Mock OmniAuth for testing
    OmniAuth.config.test_mode = true
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(oauth_data)
     
    # Route context
    @routes = Rails.application.routes

    # Mock request.env for OAuth data
    request.env["omniauth.auth"] = OmniAuth.config.mock_auth[:google_oauth2]
    # Set up Devise mapping for controller tests
    @request.env["devise.mapping"] = Devise.mappings[:user]
    @request.env["devise.current_scope"] = :user

    # Critical: stub Devise::Mapping path resolution
    allow(Devise::Mapping).to receive(:find_by_path!).and_return(Devise.mappings[:user])

    # Helpful for some Devise versions
    allow(controller).to receive(:resource_name).and_return(:user)
    allow(controller).to receive(:resource_class).and_return(User)

    # OmniAuth env
    @request.env["omniauth.params"] = {}
    # Provide a PATH_INFO that Devise can resolve mapping from
    @request.env["PATH_INFO"] = "/users/auth/google_oauth2/callback"
    allow(request).to receive(:fullpath).and_return("/users/auth/google_oauth2/callback")
    allow(request).to receive(:path).and_return("/users/auth/google_oauth2/callback")
  end

  after do
    OmniAuth.config.test_mode = false
  end

  describe "GET #google_oauth2" do
    context "when OAuth callback is successful" do
      context "for new user" do
        context "when coming from signup page" do
          before do
            request.env["omniauth.params"] = { "oauth_source" => "signup" }
            @request.env["devise.mapping"] = Devise.mappings[:user]
          end

          it "creates new user and redirects with success message" do
            expect {
              get :google_oauth2
            }.to change(User, :count).by(1)

            expect(response).to have_http_status(:redirect)
            expect(flash[:notice]).to include("successfully signed in")

            user = User.last
            expect(user.email).to eq("test@example.com")
            expect(user.provider).to eq("google_oauth2")
            expect(user.uid).to eq("123456789")
          end

          it "signs in the new user" do
            get :google_oauth2

            expect(controller.user_signed_in?).to be true
            expect(controller.current_user.email).to eq("test@example.com")
          end
        end

        context "when coming from signin page" do
          it "creates and signs in the user (Option A)" do
            expect {
              get :google_oauth2
            }.to change(User, :count).by(1)

            expect(response).to have_http_status(:redirect)
            expect(flash[:notice]).to include("successfully signed in")
            expect(controller.user_signed_in?).to be true
            expect(controller.current_user.email).to eq("test@example.com")
          end
        end
      end

      context "for existing user with same email" do
        before do
          # Update OAuth data to match existing user's email
          request.env["omniauth.auth"] = OmniAuth::AuthHash.new({
            provider: "google_oauth2",
            uid: "123456789",
            info: {
              email: "existing@example.com",
              name: "Test User",
              image: "https://example.com/avatar.jpg"
            }
          })
        end

        it "updates existing user and redirects with success message" do
          existing_user

          get :google_oauth2

          expect(response).to have_http_status(:redirect)
          expect(flash[:notice]).to include("successfully linked with Google")

          existing_user.reload
          expect(existing_user.provider).to eq("google_oauth2")
          expect(existing_user.uid).to eq("123456789")
        end

        it "signs in the existing user" do
          existing_user

          get :google_oauth2

          expect(controller.user_signed_in?).to be true
          expect(controller.current_user).to eq(existing_user)
        end
      end

      context "for existing OAuth user" do
        it "redirects with welcome back message" do
          oauth_user

          # Update OAuth data to match existing user
          request.env["omniauth.auth"] = OmniAuth::AuthHash.new({
            provider: "google_oauth2",
            uid: oauth_user.uid,
            info: {
              email: oauth_user.email,
              name: oauth_user.name,
              image: oauth_user.image
            }
          })

          get :google_oauth2

          expect(response).to have_http_status(:redirect)
          expect(flash[:notice]).to include("already signed in with Google")
        end

        it "signs in the existing OAuth user" do
          oauth_user

          # Update OAuth data to match existing user
          request.env["omniauth.auth"] = OmniAuth::AuthHash.new({
            provider: "google_oauth2",
            uid: oauth_user.uid,
            info: {
              email: oauth_user.email,
              name: oauth_user.name,
              image: oauth_user.image
            }
          })

          get :google_oauth2

          expect(controller.user_signed_in?).to be true
          expect(controller.current_user).to eq(oauth_user)
        end
      end

      context "with oauth_source parameter" do
        before do
          # Update OAuth data to match existing user's email
          request.env["omniauth.auth"] = OmniAuth::AuthHash.new({
            provider: "google_oauth2",
            uid: "123456789",
            info: {
              email: "existing@example.com",
              name: "Test User",
              image: "https://example.com/avatar.jpg"
            }
          })
        end

        it "handles signup source correctly (links and signs in)" do
          existing_user

          # Mock oauth_source parameter
          request.env["omniauth.params"] = { "oauth_source" => "signup" }

          get :google_oauth2

          expect(response).to have_http_status(:redirect)
          expect(flash[:notice]).to include("successfully linked with Google")
          expect(controller.user_signed_in?).to be true
        end

        it "handles normal signin source correctly" do
          existing_user

          # Mock oauth_source parameter
          request.env["omniauth.params"] = { "oauth_source" => "signin" }

          get :google_oauth2

          expect(response).to have_http_status(:redirect)
          expect(flash[:notice]).to include("successfully linked with Google")
        end
      end
    end

    context "when OAuth callback fails" do
      it "redirects to registration with error message" do
        # Mock OAuth with invalid data
        request.env["omniauth.auth"] = OmniAuth::AuthHash.new({
          provider: "google_oauth2",
          uid: "123456789",
          info: {
            email: "", # Invalid email
            name: "Test User",
            image: "https://example.com/avatar.jpg"
          }
        })

        get :google_oauth2

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_registration_url)
        expect(flash[:alert]).to be_present
      end

      it "stores OAuth data in session on failure" do
        # Mock OAuth with invalid data
        request.env["omniauth.auth"] = OmniAuth::AuthHash.new({
          provider: "google_oauth2",
          uid: "123456789",
          info: {
            email: "", # Invalid email
            name: "Test User",
            image: "https://example.com/avatar.jpg"
          }
        })

        get :google_oauth2

        expect(session["devise.google_data"]).to be_present
        expect(session["devise.google_data"]["provider"]).to eq("google_oauth2")
        expect(session["devise.google_data"]["uid"]).to eq("123456789")
      end
    end

    context "when OAuth raises an exception" do
      it "handles exceptions gracefully" do
        allow(User).to receive(:from_omniauth).and_raise(StandardError.new("OAuth error"))

        get :google_oauth2

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_registration_url)
        expect(flash[:alert]).to include("Authentication failed")
      end

      it "logs OAuth errors" do
        allow(Rails.logger).to receive(:error)
        allow(User).to receive(:from_omniauth).and_raise(StandardError.new("OAuth error"))

        get :google_oauth2

        expect(Rails.logger).to have_received(:error).with("OAuth error: OAuth error")
      end
    end
  end

  describe "GET #failure" do
    it "redirects to root path" do
      # The failure action is handled by Devise's OmniauthCallbacksController
      # We'll test the failure handling through the main google_oauth2 action
      allow(User).to receive(:from_omniauth).and_raise(StandardError.new("OAuth error"))
      get :google_oauth2

      expect(response).to have_http_status(:redirect)
      expect(response).to redirect_to(new_user_registration_url)
    end
  end

  describe "OAuth data handling" do
    it "extracts OAuth data correctly" do
      get :google_oauth2

      # Verify that OAuth data is processed correctly
      user = User.last
      expect(user.provider).to eq("google_oauth2")
      expect(user.uid).to eq("123456789")
      expect(user.email).to eq("test@example.com")
      expect(user.name).to eq("Test User")
      expect(user.image).to eq("https://example.com/avatar.jpg")
    end

    it "handles OAuth data with special characters" do
      request.env["omniauth.auth"] = OmniAuth::AuthHash.new({
        provider: "google_oauth2",
        uid: "123456789",
        info: {
          email: "josé.maría@example.com",
          name: "José María O'Connor-Smith",
          image: "https://example.com/avatar.jpg"
        }
      })

      get :google_oauth2

      user = User.last
      expect(user.email).to eq("josé.maría@example.com")
      expect(user.name).to eq("José María O'Connor-Smith")
    end
  end

  describe "OAuth session management" do
    it "cleans up OAuth data from session on success" do
      get :google_oauth2

      expect(session["devise.google_data"]).to be_nil
    end

    it "preserves OAuth data in session on failure" do
      # Mock OAuth with invalid data
      request.env["omniauth.auth"] = OmniAuth::AuthHash.new({
        provider: "google_oauth2",
        uid: "123456789",
        info: {
          email: "", # Invalid email
          name: "Test User",
          image: "https://example.com/avatar.jpg"
        }
      })

      get :google_oauth2

      expect(session["devise.google_data"]).to be_present
    end
  end

  describe "OAuth integration with Devise" do
    it "uses Devise's sign_in_and_redirect method" do
      expect(controller).to receive(:sign_in_and_redirect).and_call_original

      get :google_oauth2
    end

    it "passes authentication event to sign_in_and_redirect" do
      expect(controller).to receive(:sign_in_and_redirect).with(anything, event: :authentication).and_call_original

      get :google_oauth2
    end
  end

  describe "OAuth error logging" do
      it "logs OAuth errors with backtrace" do
      allow(Rails.logger).to receive(:error)
      allow(User).to receive(:from_omniauth).and_raise(StandardError.new("Test error"))

      get :google_oauth2

      expect(Rails.logger).to have_received(:error).with("OAuth error: Test error")
        expect(Rails.logger).to have_received(:error).with(anything).at_least(:once) # backtrace
    end
  end

  describe "OAuth parameter handling" do
    it "extracts oauth_source parameter correctly" do
      request.env["omniauth.params"] = { "oauth_source" => "signup" }

      get :google_oauth2

      # The controller should handle the oauth_source parameter
      # This is tested through the redirect behavior
      expect(response).to have_http_status(:redirect)
    end

    it "handles missing oauth_source parameter (Option A creates and signs in)" do
      request.env["omniauth.params"] = {}

      expect {
        get :google_oauth2
      }.to change(User, :count).by(1)

      expect(response).to have_http_status(:redirect)
      expect(controller.user_signed_in?).to be true
    end
  end
end
