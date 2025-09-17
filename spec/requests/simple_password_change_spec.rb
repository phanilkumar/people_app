require 'rails_helper'

RSpec.describe 'Password Change Integration', type: :request do
  let(:user) { create(:user_with_current_password) }
  let(:current_password) { 'CurrentPass123@' }

  describe 'Password change via PATCH /users' do
    before do
      sign_in user
    end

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
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to include('cannot be the same as your current password')
      end
    end

    context 'with weak password' do
      let(:weak_password_params) do
        {
          user: {
            current_password: current_password,
            password: 'weak',
            password_confirmation: 'weak'
          }
        }
      end

      it 'rejects the password change' do
        patch user_registration_path, params: weak_password_params
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to include('Password')
      end
    end
  end

  describe 'Password reset flow' do
    it 'sends password reset email' do
      expect {
        post user_password_path, params: { user: { email: user.email } }
      }.to change { ActionMailer::Base.deliveries.count }.by(1)
      
      expect(response).to have_http_status(:redirect)
      expect(response).to redirect_to(new_user_session_path)
    end
  end
end
