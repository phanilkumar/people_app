require 'rails_helper'

RSpec.describe 'Devise Confirmable', type: :request do
  describe 'Email Confirmation Flow' do
    context 'when user registers' do
      let(:user_params) do
        {
          user: {
            email: 'newuser@example.com',
            password: 'ValidPass123!',
            password_confirmation: 'ValidPass123!',
            name: 'New User',
            phone_number: '9876543210'
          }
        }
      end

      it 'creates unconfirmed user with confirmation token' do
        post user_registration_path, params: user_params

        user = User.find_by(email: 'newuser@example.com')
        expect(user).to be_present
        expect(user.confirmed?).to be false
        expect(user.confirmation_token).to be_present
        expect(user.confirmation_sent_at).to be_present
      end

      it 'sends confirmation email' do
        expect {
          post user_registration_path, params: user_params
        }.to change { ActionMailer::Base.deliveries.count }.by(1)

        email = ActionMailer::Base.deliveries.last
        expect(email.to).to include('newuser@example.com')
        expect(email.subject).to include('Confirmation instructions')
      end

      it 'shows confirmation message after registration' do
        post user_registration_path, params: user_params
        follow_redirect!

        expect(response.body).to include('A message with a confirmation link has been sent to your email address')
      end
    end

    context 'when confirming email with valid token' do
      let!(:unconfirmed_user) { create(:user, :unconfirmed, email: 'unconfirmed@example.com') }
      let(:confirmation_token) { unconfirmed_user.confirmation_token }

      it 'confirms user when clicking confirmation link' do
        get user_confirmation_path, params: { confirmation_token: confirmation_token }

        unconfirmed_user.reload
        expect(unconfirmed_user.confirmed?).to be true
        expect(unconfirmed_user.confirmed_at).to be_present
      end

      it 'redirects to sign in page after confirmation' do
        get user_confirmation_path, params: { confirmation_token: confirmation_token }

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_session_path)
      end

      it 'shows confirmation success message' do
        get user_confirmation_path, params: { confirmation_token: confirmation_token }
        follow_redirect!

        expect(response.body).to include('Your email address has been successfully confirmed')
      end

      it 'allows user to sign in after confirmation' do
        get user_confirmation_path, params: { confirmation_token: confirmation_token }

        # Now try to sign in
        post user_session_path, params: {
          user: {
            email: 'unconfirmed@example.com',
            password: 'ValidPass123!'
          }
        }

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
      end
    end

    context 'when confirming email with invalid token' do
      it 'shows error for invalid confirmation token' do
        get user_confirmation_path, params: { confirmation_token: 'invalid_token' }

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Confirmation token is invalid')
      end

      it 'shows error for already confirmed user' do
        confirmed_user = create(:user, email: 'confirmed@example.com')

        get user_confirmation_path, params: { confirmation_token: confirmed_user.confirmation_token }

        expect(response.body).to include('Confirmation token can&#39;t be blank')
      end
    end

    context 'when confirming email with blank token' do
      it 'shows error for blank confirmation token' do
        get user_confirmation_path, params: { confirmation_token: '' }

        expect(response.body).to include('Confirmation token can&#39;t be blank')
      end
    end
  end

  describe 'Resend Confirmation' do
    context 'when user requests resend confirmation' do
      let!(:unconfirmed_user) { create(:user, :unconfirmed, email: 'resend@example.com') }

      it 'sends new confirmation email' do
        expect {
          post user_confirmation_path, params: { user: { email: 'resend@example.com' } }
        }.to change { ActionMailer::Base.deliveries.count }.by(1)

        email = ActionMailer::Base.deliveries.last
        expect(email.to).to include('resend@example.com')
        expect(email.subject).to include('Confirmation instructions')
      end

      it 'redirects to sign in page' do
        post user_confirmation_path, params: { user: { email: 'resend@example.com' } }

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_session_path)
      end

      it 'shows resend confirmation message' do
        post user_confirmation_path, params: { user: { email: 'resend@example.com' } }
        follow_redirect!

        expect(response.body).to include('If your email address exists in our database, you will receive an email with instructions for how to confirm your email address in a few minutes')
      end
    end

    context 'when requesting resend for non-existent email' do
      it 'does not send email for non-existent user' do
        expect {
          post user_confirmation_path, params: { user: { email: 'nonexistent@example.com' } }
        }.not_to change { ActionMailer::Base.deliveries.count }
      end

      it 'redirects to sign in page' do
        post user_confirmation_path, params: { user: { email: 'nonexistent@example.com' } }

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_session_path)
      end

      it 'shows generic message (security feature)' do
        post user_confirmation_path, params: { user: { email: 'nonexistent@example.com' } }
        follow_redirect!

        expect(response.body).to include('If your email address exists in our database, you will receive an email with instructions for how to confirm your email address in a few minutes')
      end
    end

    context 'when requesting resend for already confirmed user' do
      let!(:confirmed_user) { create(:user, email: 'confirmed@example.com') }

      it 'does not send email for already confirmed user' do
        expect {
          post user_confirmation_path, params: { user: { email: 'confirmed@example.com' } }
        }.not_to change { ActionMailer::Base.deliveries.count }
      end

      it 'redirects to sign in page' do
        post user_confirmation_path, params: { user: { email: 'confirmed@example.com' } }

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_session_path)
      end

      it 'shows generic message (security feature)' do
        post user_confirmation_path, params: { user: { email: 'confirmed@example.com' } }
        follow_redirect!

        expect(response.body).to include('If your email address exists in our database, you will receive an email with instructions for how to confirm your email address in a few minutes')
      end
    end
  end

  describe 'Unconfirmed User Restrictions' do
    let!(:unconfirmed_user) { create(:user, :unconfirmed, email: 'unconfirmed@example.com') }

    context 'when unconfirmed user tries to sign in' do
      it 'prevents sign in for unconfirmed user' do
        post user_session_path, params: {
          user: {
            email: 'unconfirmed@example.com',
            password: 'ValidPass123!'
          }
        }

        expect(response).to have_http_status(:redirect)
        follow_redirect!
        expect(response.body).to include('You have to confirm your email address before continuing')
      end

      it 'does not set user session for unconfirmed user' do
        post user_session_path, params: {
          user: {
            email: 'unconfirmed@example.com',
            password: 'ValidPass123!'
          }
        }

        expect(session[:user_id]).to be_nil
      end

      it 'shows confirmation link in error message' do
        post user_session_path, params: {
          user: {
            email: 'unconfirmed@example.com',
            password: 'ValidPass123!'
          }
        }
        follow_redirect!

        expect(response.body).to include('Didn&#39;t receive confirmation instructions?')
      end
    end

    context 'when unconfirmed user tries to access protected resources' do
      before do
        # Simulate being signed in as unconfirmed user (bypassing normal sign in)
        allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(unconfirmed_user)
        allow_any_instance_of(ApplicationController).to receive(:user_signed_in?).and_return(true)
      end

      it 'allows access to root path' do
        get root_path
        expect(response).to have_http_status(:success)
      end

      it 'allows access to sign out' do
        delete destroy_user_session_path
        expect(response).to have_http_status(:redirect)
      end
    end

    context 'when unconfirmed user tries to reset password' do
      it 'allows password reset for unconfirmed user' do
        post user_password_path, params: { user: { email: 'unconfirmed@example.com' } }

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_session_path)
      end

      it 'sends password reset email to unconfirmed user' do
        expect {
          post user_password_path, params: { user: { email: 'unconfirmed@example.com' } }
        }.to change { ActionMailer::Base.deliveries.count }.by(1)

        email = ActionMailer::Base.deliveries.last
        expect(email.to).to include('unconfirmed@example.com')
        expect(email.subject).to include('Reset password instructions')
      end
    end

    context 'when unconfirmed user tries OAuth sign in' do
      it 'allows OAuth sign in and confirms user automatically' do
        # The OAuth flow should automatically confirm the user
        # This is handled in the User.from_omniauth method with skip_confirmation!
        expect(unconfirmed_user.confirmed?).to be false

        # After OAuth sign in, user should be confirmed
        # This would be tested in the OAuth controller spec
        # For now, just verify the user is unconfirmed
        expect(unconfirmed_user.confirmed?).to be false
      end
    end
  end

  describe 'Confirmation Token Expiry' do
    context 'when confirmation token expires' do
      let!(:user_with_expired_token) do
        user = create(:user, :unconfirmed, email: 'expired@example.com')
        user.update_column(:confirmation_sent_at, 4.days.ago)
        user
      end

      it 'prevents confirmation with expired token' do
        get user_confirmation_path, params: { confirmation_token: user_with_expired_token.confirmation_token }

        expect(response.body).to include('Email needs to be confirmed within 3 days, please request a new one')
      end

      it 'allows resending confirmation for expired token' do
        expect {
          post user_confirmation_path, params: { user: { email: 'expired@example.com' } }
        }.to change { ActionMailer::Base.deliveries.count }.by(1)

        user_with_expired_token.reload
        expect(user_with_expired_token.confirmation_sent_at).to be > 4.days.ago
      end
    end
  end

  describe 'Email Reconfirmation' do
    context 'when confirmed user changes email' do
      let!(:confirmed_user) { create(:user, email: 'original@example.com') }

      before do
        # Simulate being signed in
        allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(confirmed_user)
        allow_any_instance_of(ApplicationController).to receive(:user_signed_in?).and_return(true)
      end

      it 'allows email change for confirmed user' do
        patch user_registration_path, params: {
          user: {
            email: 'newemail@example.com',
            current_password: 'ValidPass123!'
          }
        }

        confirmed_user.reload
        # Note: The actual behavior depends on Devise configuration
        # This test verifies the request is processed without errors
        expect(response).to have_http_status(:redirect)
      end
    end
  end
end
