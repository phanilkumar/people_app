require 'rails_helper'

RSpec.describe 'Devise Registration', type: :request do
  describe 'GET /users/sign_up' do
    context 'when user is not signed in' do
      it 'renders the registration form' do
        get new_user_registration_path
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Sign up')
        expect(response.body).to include('email')
        expect(response.body).to include('password')
        expect(response.body).to include('password_confirmation')
      end

      it 'includes proper form attributes' do
        get new_user_registration_path
        expect(response.body).to include('form')
        expect(response.body).to include('needs-validation')
        expect(response.body).to include('novalidate')
        expect(response.body).to include('autocomplete="email"')
        expect(response.body).to include('autocomplete="new-password"')
      end

      it 'includes minimum password length information' do
        get new_user_registration_path
        expect(response.body).to include('characters minimum')
      end

      it 'includes sign in link' do
        get new_user_registration_path
        expect(response.body).to include('Log in')
      end
    end

    context 'when user is already signed in' do
      let(:user) { create(:user) }

      before { login_as(user, scope: :user) }

      it 'redirects to root path' do
        get new_user_registration_path
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
      end
    end
  end

  describe 'POST /users' do
    context 'with valid registration data' do
      let(:valid_params) do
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

      it 'creates a new user' do
        expect {
          post user_registration_path, params: valid_params
        }.to change(User, :count).by(1)
      end

      it 'creates user with correct attributes' do
        post user_registration_path, params: valid_params
        user = User.last
        expect(user.email).to eq('newuser@example.com')
        expect(user.valid_password?('ValidPass123!')).to be true
      end

      it 'redirects to root path after successful registration' do
        post user_registration_path, params: valid_params
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(root_path)
      end

      it 'sets flash notice message' do
        post user_registration_path, params: valid_params
        follow_redirect!
        expect(response.body).to include('A message with a confirmation link has been sent to your email address')
      end

      it 'does not confirm user by default (confirmable module)' do
        post user_registration_path, params: valid_params
        user = User.last
        expect(user.confirmed?).to be false
        expect(user.confirmation_token).to be_present
      end
    end

    context 'with invalid email' do
      let(:invalid_email_params) do
        {
          user: {
            email: 'invalid-email',
            password: 'ValidPass123!',
            password_confirmation: 'ValidPass123!',
            phone_number: '9876543210'
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post user_registration_path, params: invalid_email_params
        }.not_to change(User, :count)
      end

      it 'renders new template with email error' do
        post user_registration_path, params: invalid_email_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('Email is invalid')
      end
    end

    context 'with blank email' do
      let(:blank_email_params) do
        {
          user: {
            email: '',
            password: 'ValidPass123!',
            password_confirmation: 'ValidPass123!',
            phone_number: '9876543210'
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post user_registration_path, params: blank_email_params
        }.not_to change(User, :count)
      end

      it 'renders new template with email error' do
        post user_registration_path, params: blank_email_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Email can&#39;t be blank")
      end
    end

    context 'with duplicate email' do
      let!(:existing_user) { create(:user, email: 'existing@example.com') }
      let(:duplicate_email_params) do
        {
          user: {
            email: 'existing@example.com',
            password: 'ValidPass123!',
            password_confirmation: 'ValidPass123!',
            phone_number: '9876543210'
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post user_registration_path, params: duplicate_email_params
        }.not_to change(User, :count)
      end

      it 'renders new template with email error' do
        post user_registration_path, params: duplicate_email_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('Email has already been taken')
      end
    end

    context 'with weak password' do
      let(:weak_password_params) do
        {
          user: {
            email: 'newuser@example.com',
            password: 'weak',
            password_confirmation: 'weak',
            phone_number: '9876543210'
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post user_registration_path, params: weak_password_params
        }.not_to change(User, :count)
      end

      it 'renders new template with password error' do
        post user_registration_path, params: weak_password_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('Password is too short')
        expect(response.body).to include('must contain alpha numeric with special char')
      end
    end

    context 'with password too short' do
      let(:short_password_params) do
        {
          user: {
            email: 'newuser@example.com',
            password: 'Ab1!',
            password_confirmation: 'Ab1!',
            phone_number: '9876543210'
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post user_registration_path, params: short_password_params
        }.not_to change(User, :count)
      end

      it 'renders new template with password length error' do
        post user_registration_path, params: short_password_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('Password is too short')
      end
    end

    context 'with password missing uppercase letter' do
      let(:no_uppercase_params) do
        {
          user: {
            email: 'newuser@example.com',
            password: 'validpass123!',
            password_confirmation: 'validpass123!',
            phone_number: '9876543210'
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post user_registration_path, params: no_uppercase_params
        }.not_to change(User, :count)
      end

      it 'renders new template with password format error' do
        post user_registration_path, params: no_uppercase_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('must contain alpha numeric with special char')
      end
    end

    context 'with password missing lowercase letter' do
      let(:no_lowercase_params) do
        {
          user: {
            email: 'newuser@example.com',
            password: 'VALIDPASS123!',
            password_confirmation: 'VALIDPASS123!',
            phone_number: '9876543210'
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post user_registration_path, params: no_lowercase_params
        }.not_to change(User, :count)
      end

      it 'renders new template with password format error' do
        post user_registration_path, params: no_lowercase_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('must contain alpha numeric with special char')
      end
    end

    context 'with password missing number' do
      let(:no_number_params) do
        {
          user: {
            email: 'newuser@example.com',
            password: 'ValidPassword!',
            password_confirmation: 'ValidPassword!',
            phone_number: '9876543210'
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post user_registration_path, params: no_number_params
        }.not_to change(User, :count)
      end

      it 'renders new template with password format error' do
        post user_registration_path, params: no_number_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('must contain alpha numeric with special char')
      end
    end

    context 'with password missing special character' do
      let(:no_special_params) do
        {
          user: {
            email: 'newuser@example.com',
            password: 'ValidPass123',
            password_confirmation: 'ValidPass123',
            phone_number: '9876543210'
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post user_registration_path, params: no_special_params
        }.not_to change(User, :count)
      end

      it 'renders new template with password format error' do
        post user_registration_path, params: no_special_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('must contain alpha numeric with special char')
      end
    end

    context 'with password containing spaces' do
      let(:password_with_spaces_params) do
        {
          user: {
            email: 'newuser@example.com',
            password: 'Valid Pass123!',
            password_confirmation: 'Valid Pass123!',
            phone_number: '9876543210'
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post user_registration_path, params: password_with_spaces_params
        }.not_to change(User, :count)
      end

      it 'renders new template with password format error' do
        post user_registration_path, params: password_with_spaces_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('must contain alpha numeric with special char')
      end
    end

    context 'with password confirmation mismatch' do
      let(:mismatch_params) do
        {
          user: {
            email: 'newuser@example.com',
            password: 'ValidPass123!',
            password_confirmation: 'DifferentPass123!',
            phone_number: '9876543210'
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post user_registration_path, params: mismatch_params
        }.not_to change(User, :count)
      end

      it 'renders new template with confirmation error' do
        post user_registration_path, params: mismatch_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Password confirmation doesn&#39;t match Password")
      end
    end

    context 'with blank password' do
      let(:blank_password_params) do
        {
          user: {
            email: 'newuser@example.com',
            password: '',
            password_confirmation: '',
            phone_number: '9876543210'
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post user_registration_path, params: blank_password_params
        }.not_to change(User, :count)
      end

      it 'renders new template with password error' do
        post user_registration_path, params: blank_password_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Password can&#39;t be blank")
      end
    end

    context 'with password too long' do
      let(:long_password_params) do
        {
          user: {
            email: 'newuser@example.com',
            password: 'ValidPass123!ValidPass123!ValidPass123!',
            password_confirmation: 'ValidPass123!ValidPass123!ValidPass123!',
            phone_number: '9876543210'
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post user_registration_path, params: long_password_params
        }.not_to change(User, :count)
      end

      it 'renders new template with password length error' do
        post user_registration_path, params: long_password_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('Password is too long')
      end
    end

    context 'with all fields blank' do
      let(:blank_params) do
        {
          user: {
            email: '',
            password: '',
            password_confirmation: '',
            phone_number: ''
          }
        }
      end

      it 'does not create a new user' do
        expect {
          post user_registration_path, params: blank_params
        }.not_to change(User, :count)
      end

      it 'renders new template with multiple errors' do
        post user_registration_path, params: blank_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Email can&#39;t be blank")
        expect(response.body).to include("Password can&#39;t be blank")
      end
    end

    context 'with special characters in email' do
      let(:special_email_params) do
        {
          user: {
            email: 'user+tag@example.com',
            password: 'ValidPass123!',
            password_confirmation: 'ValidPass123!',
            name: 'New User',
            phone_number: '9876543210'
          }
        }
      end

      it 'creates a new user with valid special character email' do
        expect {
          post user_registration_path, params: special_email_params
        }.to change(User, :count).by(1)

        user = User.last
        expect(user.email).to eq('user+tag@example.com')
      end
    end

    context 'with international email' do
      let(:international_email_params) do
        {
          user: {
            email: '用户@example.com',
            password: 'ValidPass123!',
            password_confirmation: 'ValidPass123!',
            name: 'New User',
            phone_number: '9876543210'
          }
        }
      end

      it 'creates a new user with international email' do
        expect {
          post user_registration_path, params: international_email_params
        }.to change(User, :count).by(1)

        user = User.last
        expect(user.email).to eq('用户@example.com')
      end
    end
  end
end
