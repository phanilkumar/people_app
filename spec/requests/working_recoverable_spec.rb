require 'rails_helper'

RSpec.describe 'Working Devise Recoverable Tests', type: :request do
  let(:user) { create(:user) }
  let(:new_password) { 'NewSecurePass123!' }

  describe 'Password Reset Request' do
    describe 'GET /users/password/new' do
      it 'renders the password reset request form' do
        get new_user_password_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Forgot your password?')
      end
    end

    describe 'POST /users/password' do
      it 'sends password reset email for valid user' do
        expect {
          post user_password_path, params: { user: { email: user.email } }
        }.to change { ActionMailer::Base.deliveries.count }.by(1)

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_session_path)
      end

      it 'does not send email for non-existent user' do
        expect {
          post user_password_path, params: { user: { email: 'nonexistent@example.com' } }
        }.not_to change { ActionMailer::Base.deliveries.count }

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_session_path)
      end

      it 'shows success message after redirect' do
        post user_password_path, params: { user: { email: user.email } }
        follow_redirect!
        expect(response.body).to include('If your email address exists in our database, you will receive a password recovery link')
      end
    end
  end

  describe 'Password Reset with Token' do
    # Get reset token from the email that was sent
    let(:reset_token) do
      # Send reset password email
      post user_password_path, params: { user: { email: user.email } }

      # Get the token from the email - extract the raw token from the URL
      email = ActionMailer::Base.deliveries.last
      email.body.to_s.match(/reset_password_token=([^"'\s]+)/)[1]
    end

    describe 'GET /users/password/edit' do
      it 'renders the password reset form with valid token' do
        get edit_user_password_path, params: { reset_password_token: reset_token }
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Change your password')
      end

      it 'renders form with invalid token' do
        get edit_user_password_path, params: { reset_password_token: 'invalid_token' }
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Change your password')
      end
    end

    describe 'PATCH /users/password' do
      it 'successfully resets password with valid token' do
        patch user_password_path, params: {
          user: {
            reset_password_token: reset_token,
            password: new_password,
            password_confirmation: new_password
          }
        }

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)

        user.reload
        expect(user.valid_password?(new_password)).to be true
      end

      it 'rejects password reset with invalid token' do
        patch user_password_path, params: {
          user: {
            reset_password_token: 'invalid_token',
            password: new_password,
            password_confirmation: new_password
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
      end

      it 'rejects password reset with password confirmation mismatch' do
        patch user_password_path, params: {
          user: {
            reset_password_token: reset_token,
            password: new_password,
            password_confirmation: 'DifferentPass123!'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
      end

      it 'rejects password reset with weak password' do
        patch user_password_path, params: {
          user: {
            reset_password_token: reset_token,
            password: 'weak',
            password_confirmation: 'weak'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end

  describe 'Token Generation and Validation' do
    it 'generates reset token when password reset is requested' do
      expect {
        post user_password_path, params: { user: { email: user.email } }
      }.to change { user.reload.reset_password_token }.from(nil)

      expect(user.reset_password_sent_at).to be_present
    end

    it 'generates unique tokens for multiple requests' do
      # First request
      post user_password_path, params: { user: { email: user.email } }
      token1 = user.reload.reset_password_token

      # Second request
      post user_password_path, params: { user: { email: user.email } }
      token2 = user.reload.reset_password_token

      expect(token1).to be_present
      expect(token2).to be_present
      expect(token1).not_to eq(token2)
    end
  end

  describe 'Edge Cases' do
    it 'handles blank email gracefully' do
      post user_password_path, params: { user: { email: '' } }
      expect(response).to have_http_status(:redirect)
      follow_redirect!
      expect(response.body).to include('If your email address exists in our database, you will receive a password recovery link')
    end

    it 'handles malformed email gracefully' do
      post user_password_path, params: { user: { email: 'invalid-email' } }
      expect(response).to have_http_status(:redirect)
      follow_redirect!
      expect(response.body).to include('If your email address exists in our database, you will receive a password recovery link')
    end

    it 'allows password reset for unconfirmed users' do
      unconfirmed_user = create(:user, :unconfirmed)

      expect {
        post user_password_path, params: { user: { email: unconfirmed_user.email } }
      }.to change { ActionMailer::Base.deliveries.count }.by(1) # only reset email

      expect(response).to have_http_status(:redirect)
    end

    it 'allows password reset for locked users' do
      locked_user = create(:user, :locked)

      expect {
        post user_password_path, params: { user: { email: locked_user.email } }
      }.to change { ActionMailer::Base.deliveries.count }.by(1)

      expect(response).to have_http_status(:redirect)
    end
  end
end
