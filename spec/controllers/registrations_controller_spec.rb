require 'rails_helper'

RSpec.describe Devise::RegistrationsController, type: :controller do
  let(:user) { create(:user_with_current_password) }
  let(:current_password) { 'CurrentPass123@' }

  before do
    @request.env["devise.mapping"] = Devise.mappings[:user]
  end

  describe 'GET #edit' do
    context 'when user is signed in' do
      before { sign_in user }

      it 'renders the edit template' do
        get :edit
        expect(response).to have_http_status(:success)
        expect(response).to render_template(:edit)
      end
    end

    context 'when user is not signed in' do
      it 'redirects to sign in page' do
        get :edit
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe 'PATCH #update' do
    before { sign_in user }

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

      it 'updates the password successfully' do
        patch :update, params: valid_params
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
        
        user.reload
        expect(user.valid_password?(new_password)).to be true
      end

      it 'sets flash notice' do
        patch :update, params: valid_params
        expect(flash[:notice]).to eq('Your account has been updated successfully')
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

      it 'renders edit template with errors' do
        patch :update, params: invalid_params
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response).to render_template(:edit)
        expect(assigns(:user).errors[:current_password]).to include('is invalid')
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

      it 'renders edit template with errors' do
        patch :update, params: same_password_params
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response).to render_template(:edit)
        expect(assigns(:user).errors[:password]).to include('cannot be the same as your current password')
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

      it 'renders edit template with errors' do
        patch :update, params: weak_password_params
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response).to render_template(:edit)
        expect(assigns(:user).errors[:password]).not_to be_empty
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

      it 'renders edit template with errors' do
        patch :update, params: mismatch_params
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response).to render_template(:edit)
        expect(assigns(:user).errors[:password_confirmation]).to include("doesn't match Password")
      end
    end
  end

  describe 'POST #create' do
    context 'with valid user data' do
      let(:valid_user_params) do
        {
          user: {
            email: 'newuser@example.com',
            password: 'ValidPass123!',
            password_confirmation: 'ValidPass123!'
          }
        }
      end

      it 'creates a new user' do
        expect {
          post :create, params: valid_user_params
        }.to change(User, :count).by(1)
      end

      it 'redirects to root path' do
        post :create, params: valid_user_params
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
      end
    end

    context 'with weak password' do
      let(:weak_password_params) do
        {
          user: {
            email: 'newuser@example.com',
            password: 'weak',
            password_confirmation: 'weak'
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post :create, params: weak_password_params
        }.not_to change(User, :count)
      end

      it 'renders new template with errors' do
        post :create, params: weak_password_params
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response).to render_template(:new)
        expect(assigns(:user).errors[:password]).not_to be_empty
      end
    end
  end
end
