require 'rails_helper'

RSpec.describe User, type: :model do
  # Clean up before each test
  before(:each) do
    User.delete_all
    # Also clean up any existing data that might interfere
    ActiveRecord::Base.connection.execute("TRUNCATE users RESTART IDENTITY CASCADE") if ActiveRecord::Base.connection.table_exists?('users')
  end

  # Test data setup
  let(:valid_attributes) do
    {
      email: 'test@example.com',
      password: 'TestPass123!',
      password_confirmation: 'TestPass123!',
      name: 'Test User',
      phone_number: '+919876543210'
    }
  end

  describe 'User Model Integration Tests' do
    context 'Basic User Creation' do
      it 'creates a valid user with all required fields' do
        user = User.new(valid_attributes)
        
        expect(user).to be_valid
        user.skip_confirmation!
        expect { user.save! }.not_to raise_error
        expect(user).to be_persisted
      end

      it 'validates required fields' do
        user = User.new
        expect(user).not_to be_valid
        expect(user.errors[:email]).to include("can't be blank")
        expect(user.errors[:name]).to include("can't be blank")
        expect(user.errors[:phone_number]).to include("can't be blank")
        expect(user.errors[:password]).to include("can't be blank")
      end
    end

    context 'Email Validation' do
      it 'normalizes email to lowercase' do
        user = User.new(
          email: 'TEST@EXAMPLE.COM',
          password: 'TestPass123!',
          password_confirmation: 'TestPass123!',
          name: 'Test User',
          phone_number: '+919876543210'
        )
        user.valid?
        expect(user.email).to eq('test@example.com')
      end

      it 'enforces email uniqueness' do
        user1 = User.new(valid_attributes)
        user1.skip_confirmation!
        user1.save!
        
        user2 = User.new(
          email: 'TEST@EXAMPLE.COM',
          password: 'TestPass123!',
          password_confirmation: 'TestPass123!',
          name: 'Test User Two',
          phone_number: '+919876543211'
        )
        
        expect(user2).not_to be_valid
        expect(user2.errors[:email]).to include('has already been taken')
      end
    end

    context 'Name Validation' do
      it 'accepts valid names' do
        valid_names = [
          'John Doe',
          'José María',
          'François',
          "O'Connor",
          'Jean-Pierre',
          'Dr. Smith'
        ]

        valid_names.each do |name|
          user = User.new(
            email: "test#{name.gsub(/\s/, '')}@example.com",
            password: 'TestPass123!',
            password_confirmation: 'TestPass123!',
            name: name,
            phone_number: '+919876543210'
          )
          expect(user).to be_valid, "Expected name '#{name}' to be valid"
        end
      end

      it 'rejects names with invalid characters' do
        user = User.new(
          email: 'test@example.com',
          password: 'TestPass123!',
          password_confirmation: 'TestPass123!',
          name: 'John123',
          phone_number: '+919876543210'
        )
        
        expect(user).not_to be_valid
        expect(user.errors[:name]).to include('can only contain letters, spaces, hyphens, apostrophes, and periods')
      end
    end

    context 'Phone Number Validation' do
      it 'normalizes phone numbers' do
        user = User.new(
          email: 'test@example.com',
          password: 'TestPass123!',
          password_confirmation: 'TestPass123!',
          name: 'Test User',
          phone_number: '09876543210'
        )
        user.valid?
        expect(user.phone_number).to eq('+919876543210')
      end

      it 'enforces phone number uniqueness' do
        user1 = User.new(valid_attributes)
        user1.skip_confirmation!
        user1.save!
        
        user2 = User.new(
          email: 'test2@example.com',
          password: 'TestPass123!',
          password_confirmation: 'TestPass123!',
          name: 'Test User Two',
          phone_number: '+919876543210'
        )
        
        expect(user2).not_to be_valid
        expect(user2.errors[:phone_number]).to include('has already been taken')
      end
    end

    context 'Password Validation' do
      it 'accepts valid passwords' do
        valid_passwords = [
          'TestPass123!',
          'MyPassword1@',
          'SecurePass2#'
        ]

        valid_passwords.each do |password|
          user = User.new(
            email: "test#{password.gsub(/[^a-zA-Z0-9]/, '')}@example.com",
            password: password,
            password_confirmation: password,
            name: 'Test User',
            phone_number: '+919876543210'
          )
          expect(user).to be_valid, "Expected password '#{password}' to be valid"
        end
      end

      it 'rejects invalid passwords' do
        user = User.new(
          email: 'test@example.com',
          password: 'weak',
          password_confirmation: 'weak',
          name: 'Test User',
          phone_number: '+919876543210'
        )
        
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('is too short (minimum is 8 characters)')
      end
    end

    context 'OAuth Functionality' do
      it 'creates OAuth user' do
        oauth_attributes = valid_attributes.merge(
          email: 'oauth@example.com',
          name: 'OAuth User',
          provider: 'google_oauth2',
          uid: '123456789'
        )
        
        user = User.new(oauth_attributes)
        user.skip_confirmation!
        user.save!
        
        expect(user).to be_persisted
        expect(user.provider).to eq('google_oauth2')
        expect(user.uid).to eq('123456789')
      end

      it 'identifies OAuth users' do
        oauth_user = User.new(provider: 'google_oauth2', uid: '123456789')
        regular_user = User.new(provider: nil, uid: nil)
        
        expect(oauth_user.send(:oauth_user?)).to be true
        expect(regular_user.send(:oauth_user?)).to be false
      end
    end

    context 'Database Constraints' do
      it 'enforces NOT NULL constraint on name' do
        expect {
          ActiveRecord::Base.connection.execute(
            "INSERT INTO users (email, phone_number, created_at, updated_at) VALUES ('test@example.com', '+919876543210', NOW(), NOW())"
          )
        }.to raise_error(ActiveRecord::StatementInvalid, /null value.*name/)
      end

      it 'enforces NOT NULL constraint on phone_number' do
        expect {
          ActiveRecord::Base.connection.execute(
            "INSERT INTO users (email, name, created_at, updated_at) VALUES ('test@example.com', 'Test User', NOW(), NOW())"
          )
        }.to raise_error(ActiveRecord::StatementInvalid, /null value.*phone_number/)
      end

      it 'allows NULL values for OAuth fields' do
        expect {
          ActiveRecord::Base.connection.execute(
            "INSERT INTO users (email, name, phone_number, provider, uid, created_at, updated_at) VALUES ('test@example.com', 'Test User', '+919876543210', NULL, NULL, NOW(), NOW())"
          )
        }.not_to raise_error
      end
    end

    context 'Edge Cases' do
      it 'handles Unicode names' do
        user = User.new(
          email: 'test@example.com',
          password: 'TestPass123!',
          password_confirmation: 'TestPass123!',
          name: '李小明',
          phone_number: '+919876543210'
        )
        
        expect(user).to be_valid
      end

      it 'handles long names' do
        user = User.new(
          email: 'test@example.com',
          password: 'TestPass123!',
          password_confirmation: 'TestPass123!',
          name: 'A' * 100,
          phone_number: '+919876543210'
        )
        
        expect(user).to be_valid
      end

      it 'rejects names that are too long' do
        user = User.new(
          email: 'test@example.com',
          password: 'TestPass123!',
          password_confirmation: 'TestPass123!',
          name: 'A' * 101,
          phone_number: '+919876543210'
        )
        
        expect(user).not_to be_valid
        expect(user.errors[:name]).to include('is too long (maximum is 100 characters)')
      end
    end

    context 'Integration Scenarios' do
      it 'handles complete user registration flow' do
        integration_attributes = valid_attributes.merge(
          email: 'integration@example.com',
          name: 'Integration User'
        )
        
        user = User.new(integration_attributes)
        
        expect(user).to be_valid
        user.skip_confirmation!
        expect { user.save! }.not_to raise_error
        expect(user).to be_persisted
        expect(user.email).to eq('integration@example.com')
        expect(user.name).to eq('Integration User')
        expect(user.phone_number).to eq('+919876543210')
      end

      it 'handles user updates' do
        update_attributes = valid_attributes.merge(
          email: 'update@example.com',
          name: 'Update User'
        )
        
        user = User.new(update_attributes)
        user.skip_confirmation!
        user.save!
        
        user.name = 'Updated Name'
        user.phone_number = '+919876543211'
        # Don't change password for updates to avoid password validation
        user.password = nil
        user.password_confirmation = nil
        
        expect(user).to be_valid
        expect { user.save! }.not_to raise_error
        expect(user.name).to eq('Updated Name')
        expect(user.phone_number).to eq('+919876543211')
      end

      it 'handles user deletion' do
        delete_attributes = valid_attributes.merge(
          email: 'delete@example.com',
          name: 'Delete User'
        )
        
        user = User.new(delete_attributes)
        user.skip_confirmation!
        user.save!
        
        user_id = user.id
        expect(user.destroy).to be_truthy
        expect(User.find_by(id: user_id)).to be_nil
      end
    end
  end
end
