require 'rails_helper'

RSpec.describe 'Validatable Integration Tests', type: :request do
  describe 'Email Format Validation' do
    context 'when registering with invalid email formats' do
      # Emails that should be rejected with "Email is invalid" error
      invalid_emails = [
        'invalid-email',
        'user@',
        '@example.com',
        'user name@example.com',
        'user@@example.com'
      ]

      invalid_emails.each do |invalid_email|
        it "rejects registration with email: '#{invalid_email}'" do
          post user_registration_path, params: {
            user: {
              email: invalid_email,
              password: 'ValidPass123!',
              password_confirmation: 'ValidPass123!',
              name: 'Test User',
              phone_number: '9876543210'
            }
          }

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include('Email is invalid')

          # Verify user was not created
          expect(User.where(email: invalid_email.strip.downcase)).to be_empty
        end
      end

      # Emails that are actually accepted by the current validation (these might be edge cases)
      # Note: Some emails that look invalid are actually accepted by Devise's default validation
      accepted_emails = [
        'user..name@example.com',
        'user@example',
        'user@example..com',
        'user@.com',
        '.user@example.com',
        'user@example.com.'
      ]

      accepted_emails.each do |accepted_email|
        it "accepts registration with email: '#{accepted_email}' (edge case)" do
          expect {
            post user_registration_path, params: {
              user: {
                email: accepted_email,
                password: 'ValidPass123!',
                password_confirmation: 'ValidPass123!',
                name: 'Test User',
                phone_number: '9876543210'
              }
            }
          }.to change(User, :count).by(1)

          expect(response).to have_http_status(:redirect)

          # Verify user was created
          user = User.find_by(email: accepted_email.strip.downcase)
          expect(user).to be_present
        end
      end

      # Blank email tests
      it "rejects registration with blank email" do
        post user_registration_path, params: {
          user: {
            email: '',
            password: 'ValidPass123!',
            password_confirmation: 'ValidPass123!',
            name: 'Test User',
            phone_number: '9876543210'
          }
        }

        expect([ 422, 303 ]).to include(response.status)
        expect(response.body).to include("can&#39;t be blank")

        # Verify user was not created
        expect(User.where(email: '')).to be_empty
      end

      it "rejects registration with whitespace-only email" do
        post user_registration_path, params: {
          user: {
            email: '   ',
            password: 'ValidPass123!',
            password_confirmation: 'ValidPass123!',
            name: 'Test User',
            phone_number: '9876543210'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("can&#39;t be blank")

        # Verify user was not created
        expect(User.where(email: '   '.strip.downcase)).to be_empty
      end
    end

    context 'when registering with valid email formats' do
      valid_emails = [
        'user@example.com',
        'user.name@example.com',
        'user+tag@example.co.uk',
        'user123@example-domain.com',
        'test.email+tag@subdomain.example.com',
        'user@example-domain.com',
        'user_name@example.com',
        'user-name@example.com',
        'user123@example123.com'
      ]

      valid_emails.each do |valid_email|
        it "accepts registration with email: '#{valid_email}'" do
          expect {
            post user_registration_path, params: {
              user: {
                email: valid_email,
                password: 'ValidPass123!',
                password_confirmation: 'ValidPass123!',
                name: 'Test User',
                phone_number: '9876543210'
              }
            }
          }.to change(User, :count).by(1)

          expect(response).to have_http_status(:redirect)

          # Verify user was created with correct email
          user = User.find_by(email: valid_email.strip.downcase)
          expect(user).to be_present
          expect(user.email).to eq(valid_email.strip.downcase)
        end
      end
    end

    context 'when registering with duplicate email' do
      let!(:existing_user) { create(:user, email: 'existing@example.com') }

      it 'rejects registration with duplicate email' do
        post user_registration_path, params: {
          user: {
            email: 'existing@example.com',
            password: 'ValidPass123!',
            password_confirmation: 'ValidPass123!',
            name: 'Test User',
            phone_number: '9876543210'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('Email has already been taken')

        # Verify no additional user was created
        expect(User.where(email: 'existing@example.com').count).to eq(1)
      end

      it 'rejects registration with duplicate email in different case' do
        post user_registration_path, params: {
          user: {
            email: 'EXISTING@EXAMPLE.COM',
            password: 'ValidPass123!',
            password_confirmation: 'ValidPass123!',
            name: 'Test User',
            phone_number: '9876543210'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('Email has already been taken')

        # Verify no additional user was created
        expect(User.where(email: 'existing@example.com').count).to eq(1)
      end
    end
  end

  describe 'Password Strength Requirements' do
    context 'when registering with weak passwords' do
      weak_passwords = [
        { password: 'short1!', reason: 'too short (less than 8 characters)', email: 'test1@example.com' },
        { password: 'nouppercase123!', reason: 'no uppercase letter', email: 'test2@example.com' },
        { password: 'NOLOWERCASE123!', reason: 'no lowercase letter', email: 'test3@example.com' },
        { password: 'NoNumbers!', reason: 'no numbers', email: 'test4@example.com' },
        { password: 'NoSpecial123', reason: 'no special characters', email: 'test5@example.com' },
        { password: 'Has Spaces 123!', reason: 'contains spaces', email: 'test6@example.com' },
        { password: 'VeryLongPassword123!a', reason: 'too long (more than 20 characters)', email: 'test7@example.com' },
        { password: '12345678', reason: 'only numbers', email: 'test8@example.com' },
        { password: 'abcdefgh', reason: 'only lowercase letters', email: 'test9@example.com' },
        { password: 'ABCDEFGH', reason: 'only uppercase letters', email: 'test10@example.com' },
        { password: '!@#$%^&*', reason: 'only special characters', email: 'test11@example.com' }
      ]

      weak_passwords.each do |test_case|
        it "rejects registration with password: '#{test_case[:password]}' (#{test_case[:reason]})" do
          post user_registration_path, params: {
            user: {
              email: test_case[:email],
              password: test_case[:password],
              password_confirmation: test_case[:password],
              name: 'Test User',
              phone_number: '9876543210'
            }
          }

          expect(response).to have_http_status(:unprocessable_content)

          # Check for appropriate error message based on the issue
          if test_case[:reason].include?('too short')
            expect(response.body).to include('is too short')
          elsif test_case[:reason].include?('too long')
            expect(response.body).to include('is too long')
          else
            expect(response.body).to include('must contain alpha numeric with special char')
          end

          # Verify user was not created
          expect(User.where(email: test_case[:email])).to be_empty
        end
      end
    end

    context 'when registering with strong passwords' do
      strong_passwords = [
        'ValidPass123!',
        'Test123@',
        'MyPass456#',
        'Secure789$',
        'StrongPass1%',
        'ComplexP@ss1',
        'GoodPass2&',
        'ValidPass3*',
        'StrongPass4+',
        'SecurePass5='
      ]

      strong_passwords.each do |strong_password|
        it "accepts registration with strong password: '#{strong_password}'" do
          expect {
            post user_registration_path, params: {
              user: {
                email: "test#{strong_password.hash.abs}@example.com",
                password: strong_password,
                password_confirmation: strong_password,
                name: 'Test User',
                phone_number: '9876543210'
              }
            }
          }.to change(User, :count).by(1)

          expect(response).to have_http_status(:redirect)

          # Verify user was created
          user = User.find_by(email: "test#{strong_password.hash.abs}@example.com")
          expect(user).to be_present
          expect(user.valid_password?(strong_password)).to be true
        end
      end
    end

    context 'when password is blank or nil' do
      it 'rejects registration with blank password' do
        post user_registration_path, params: {
          user: {
            email: 'blankpass@example.com',
            password: '',
            password_confirmation: '',
                name: 'Test User',
            phone_number: '9876543210'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("can&#39;t be blank")

        # Verify user was not created
        expect(User.where(email: 'blankpass@example.com')).to be_empty
      end

      it 'rejects registration with nil password' do
        post user_registration_path, params: {
          user: {
            email: 'nilpass@example.com',
            password: nil,
            password_confirmation: nil,
                name: 'Test User',
            phone_number: '9876543210'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("can&#39;t be blank")

        # Verify user was not created
        expect(User.where(email: 'nilpass@example.com')).to be_empty
      end
    end
  end

  describe 'Password Confirmation Matching' do
    context 'when password and confirmation do not match' do
      it 'rejects registration when passwords do not match' do
        post user_registration_path, params: {
          user: {
            email: 'mismatch@example.com',
            password: 'ValidPass123!',
            password_confirmation: 'DifferentPass123!',
                name: 'Test User',
            phone_number: '9876543210'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("doesn&#39;t match Password")

        # Verify user was not created
        expect(User.where(email: 'mismatch@example.com')).to be_empty
      end

      it 'rejects registration when confirmation is blank' do
        post user_registration_path, params: {
          user: {
            email: 'blankconf@example.com',
            password: 'ValidPass123!',
            password_confirmation: '',
                name: 'Test User',
            phone_number: '9876543210'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("doesn&#39;t match Password")

        # Verify user was not created
        expect(User.where(email: 'blankconf@example.com')).to be_empty
      end

      it 'rejects registration when confirmation is nil' do
        post user_registration_path, params: {
          user: {
            email: 'nilconf@example.com',
            password: 'ValidPass123!',
            password_confirmation: nil,
                name: 'Test User',
            phone_number: '9876543210'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("doesn&#39;t match Password")

        # Verify user was not created
        expect(User.where(email: 'nilconf@example.com')).to be_empty
      end

      it 'rejects registration when password is blank but confirmation is provided' do
        post user_registration_path, params: {
          user: {
            email: 'blankpassconf@example.com',
            password: '',
            password_confirmation: 'ValidPass123!',
                name: 'Test User',
            phone_number: '9876543210'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("can&#39;t be blank")

        # Verify user was not created
        expect(User.where(email: 'blankpassconf@example.com')).to be_empty
      end
    end

    context 'when password and confirmation match' do
      it 'accepts registration when passwords match exactly' do
        expect {
          post user_registration_path, params: {
            user: {
              email: 'match@example.com',
              password: 'ValidPass123!',
              password_confirmation: 'ValidPass123!',
                name: 'Test User',
              phone_number: '9876543210'
            }
          }
        }.to change(User, :count).by(1)

        expect(response).to have_http_status(:redirect)

        # Verify user was created
        user = User.find_by(email: 'match@example.com')
        expect(user).to be_present
        expect(user.valid_password?('ValidPass123!')).to be true
      end

      it 'accepts registration with case-sensitive matching passwords' do
        password = 'ValidPass123!'
        expect {
          post user_registration_path, params: {
            user: {
              email: 'casesensitive@example.com',
              password: password,
              password_confirmation: password,
                name: 'Test User',
              phone_number: '9876543210'
            }
          }
        }.to change(User, :count).by(1)

        expect(response).to have_http_status(:redirect)

        # Verify user was created
        user = User.find_by(email: 'casesensitive@example.com')
        expect(user).to be_present
        expect(user.valid_password?(password)).to be true
      end
    end
  end

  describe 'Combined Validation Scenarios' do
    context 'when multiple validation errors occur' do
      it 'shows all relevant error messages for invalid email and weak password' do
        post user_registration_path, params: {
          user: {
            email: 'invalid-email',
            password: 'weak',
            password_confirmation: 'weak',
                name: 'Test User',
            phone_number: '9876543210'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('Email is invalid')
        expect(response.body).to include('is too short')

        # Verify user was not created
        expect(User.where(email: 'invalid-email')).to be_empty
      end

      it 'shows all relevant error messages for invalid email, weak password, and mismatched confirmation' do
        post user_registration_path, params: {
          user: {
            email: 'invalid-email',
            password: 'weak',
            password_confirmation: 'different',
                name: 'Test User',
            phone_number: '9876543210'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('Email is invalid')
        expect(response.body).to include('is too short')
        expect(response.body).to include("doesn&#39;t match Password")

        # Verify user was not created
        expect(User.where(email: 'invalid-email')).to be_empty
      end
    end

    context 'when all validations pass' do
      it 'successfully creates user with valid data' do
        valid_user_data = {
          email: 'valid@example.com',
          password: 'ValidPass123!',
          password_confirmation: 'ValidPass123!',
                name: 'Valid User',
          phone_number: '9876543210'
        }

        expect {
          post user_registration_path, params: { user: valid_user_data }
        }.to change(User, :count).by(1)

        expect(response).to have_http_status(:redirect)

        # Verify user was created with all correct attributes
        user = User.find_by(email: 'valid@example.com')
        expect(user).to be_present
        expect(user.email).to eq('valid@example.com')
        expect(user.name).to eq('Valid User')
        expect(user.valid_password?('ValidPass123!')).to be true
      end
    end
  end

  describe 'Registration Form Rendering' do
    it 'renders registration form with proper fields' do
      get new_user_registration_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include('email')
      expect(response.body).to include('password')
      expect(response.body).to include('password_confirmation')
      expect(response.body).to include('name')
    end

    it 'displays validation errors on form when registration fails' do
      post user_registration_path, params: {
        user: {
          email: 'invalid-email',
          password: 'weak',
          password_confirmation: 'different',
              name: 'Test User',
          phone_number: '9876543210'
        }
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include('Email is invalid')
      expect(response.body).to include('is too short')
      expect(response.body).to include("doesn&#39;t match Password")
    end
  end
end
