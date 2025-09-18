require 'rails_helper'

RSpec.describe 'Password Change Integration', type: :request do
  let(:user) { create(:user_with_current_password) }
  let(:current_password) { 'CurrentPass123@' }

  before do
    sign_in user
  end

  describe 'GET /users/edit' do
    it 'renders the edit user page' do
      get edit_user_registration_path
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Edit Profile')
    end
  end

  describe 'PATCH /users' do
    context 'with valid password change' do
      let(:new_password) { 'NewValidPass123!' }
      let(:valid_params) do
        {
          user: {
            current_password: current_password,
            password: new_password,
            password_confirmation: new_password
          }
        }
      end

      it 'successfully changes the password' do
        patch user_registration_path, params: valid_params
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)

        # Verify password was actually changed
        user.reload
        expect(user.valid_password?(new_password)).to be true
        expect(user.valid_password?(current_password)).to be false
      end

      it 'shows success message' do
        patch user_registration_path, params: valid_params
        follow_redirect!
        expect(response.body).to include('Your account has been updated successfully')
      end
    end

    context 'with invalid current password' do
      let(:invalid_params) do
        {
          user: {
            current_password: 'WrongPassword123!',
            password: 'NewValidPass123!',
            password_confirmation: 'NewValidPass123!'
          }
        }
      end

      it 'rejects the password change' do
        patch user_registration_path, params: invalid_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('Current password is invalid')
      end
    end

    context 'with same password as current' do
      let(:same_password_params) do
        {
          user: {
            current_password: current_password,
            password: current_password,
            password_confirmation: current_password
          }
        }
      end

      it 'rejects the password change' do
        patch user_registration_path, params: same_password_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('cannot be the same as your current password')
      end
    end

    context 'with password confirmation mismatch' do
      let(:mismatch_params) do
        {
          user: {
            current_password: current_password,
            password: 'NewValidPass123!',
            password_confirmation: 'DifferentPass123!'
          }
        }
      end

      it 'rejects the password change' do
        patch user_registration_path, params: mismatch_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Password confirmation doesn&#39;t match Password")
      end
    end

    context 'with weak password' do
      weak_passwords = [
        { password: 'weak', description: 'too short' },
        { password: 'nouppercase123!', description: 'no uppercase' },
        { password: 'NOLOWERCASE123!', description: 'no lowercase' },
        { password: 'NoNumbers!', description: 'no numbers' },
        { password: 'NoSpecial123', description: 'no special characters' }
      ]

      weak_passwords.each do |test_case|
        it "rejects password that is #{test_case[:description]}" do
          weak_params = {
            user: {
              current_password: current_password,
              password: test_case[:password],
              password_confirmation: test_case[:password]
            }
          }

          patch user_registration_path, params: weak_params
          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include('Password')
        end
      end
    end

    context 'with password too long' do
      let(:long_password) { 'VeryLongPassword123!Extra' }
      let(:long_password_params) do
        {
          user: {
            current_password: current_password,
            password: long_password,
            password_confirmation: long_password
          }
        }
      end

      it 'rejects the password change' do
        patch user_registration_path, params: long_password_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('is too long (maximum is 20 characters)')
      end
    end

    context 'without authentication' do
      before { sign_out user }

      it 'redirects to login page' do
        patch user_registration_path, params: { user: { password: 'NewPass123!' } }
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe 'Password change via Devise password reset' do
    before { sign_out user }
    
    describe 'GET /users/password/new' do
      it 'renders the password reset request page' do
        get new_user_password_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Forgot your password?')
      end
    end

    describe 'POST /users/password' do
      it 'sends password reset email' do
        expect {
          post user_password_path, params: { user: { email: user.email } }
        }.to change { ActionMailer::Base.deliveries.count }.by(1)

        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    describe 'GET /users/password/edit' do
      let(:reset_token) do
        sign_out user
        user.send_reset_password_instructions
      end

      it 'renders the password reset form' do
        get edit_user_password_path, params: { reset_password_token: reset_token }
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Change your password')
      end
    end

    describe 'PATCH /users/password' do
      let(:reset_token) do
        sign_out user
        user.send_reset_password_instructions
      end
      let(:new_password) { 'ResetPass123!' }

      it 'successfully resets password' do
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
    end
  end
end
