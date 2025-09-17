require 'rails_helper'

RSpec.describe User, type: :model do
  describe 'validations' do
    subject { build(:user) }

    it { should validate_presence_of(:email) }
    it { should validate_uniqueness_of(:email).case_insensitive }
    it { should validate_presence_of(:password) }
    it { should validate_length_of(:password).is_at_least(8).is_at_most(20) }
  end

  describe 'Devise modules' do
    it 'includes all required Devise modules' do
      expect(User.devise_modules).to include(
        :database_authenticatable,
        :registerable,
        :recoverable,
        :rememberable,
        :validatable,
        :confirmable,
        :timeoutable,
        :trackable,
        :omniauthable,
        :lockable
      )
    end
  end

  describe 'password validation' do
    let(:user) { build(:user) }

    context 'when password meets all requirements' do
      valid_passwords = [
        'ValidPass123!',
        'Test123@',
        'MyPass456#',
        'Secure789$',
        'StrongPass1%'
      ]

      valid_passwords.each do |password|
        it "accepts #{password}" do
          user.password = password
          user.password_confirmation = password
          expect(user).to be_valid
        end
      end
    end

    context 'when password is too short' do
      it 'rejects passwords shorter than 8 characters' do
        user.password = 'Test1!'
        user.password_confirmation = 'Test1!'
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('is too short (minimum is 8 characters)')
      end
    end

    context 'when password is too long' do
      it 'rejects passwords longer than 20 characters' do
        user.password = 'VeryLongPassword123!a'
        user.password_confirmation = 'VeryLongPassword123!a'
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('is too long (maximum is 20 characters)')
      end
    end

    context 'when password lacks required character types' do
      it 'rejects passwords without uppercase letters' do
        user.password = 'lowercase123!'
        user.password_confirmation = 'lowercase123!'
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('must contain alpha numeric with special char')
      end

      it 'rejects passwords without lowercase letters' do
        user.password = 'UPPERCASE123!'
        user.password_confirmation = 'UPPERCASE123!'
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('must contain alpha numeric with special char')
      end

      it 'rejects passwords without numbers' do
        user.password = 'NoNumbers!'
        user.password_confirmation = 'NoNumbers!'
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('must contain alpha numeric with special char')
      end

      it 'rejects passwords without special characters' do
        user.password = 'NoSpecial123'
        user.password_confirmation = 'NoSpecial123'
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('must contain alpha numeric with special char')
      end
    end
  end

  describe 'password change validation' do
    let(:user) { create(:user_with_current_password) }

    context 'when changing to the same password' do
      it 'rejects the same password' do
        user.password = 'CurrentPass123@'
        user.password_confirmation = 'CurrentPass123@'
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('cannot be the same as your current password')
      end
    end

    context 'when changing to a different password' do
      it 'accepts a different valid password' do
        user.password = 'NewPass123!'
        user.password_confirmation = 'NewPass123!'
        expect(user).to be_valid
      end

      it 'accepts a password with different special character' do
        user.password = 'CurrentPass123#'
        user.password_confirmation = 'CurrentPass123#'
        expect(user).to be_valid
      end

      it 'accepts a password with different numbers' do
        user.password = 'CurrentPass456@'
        user.password_confirmation = 'CurrentPass456@'
        expect(user).to be_valid
      end
    end
  end

  describe 'lockable functionality' do
    let(:user) { create(:user) }

    it 'has correct maximum attempts configuration' do
      expect(User.maximum_attempts).to eq(7)
    end

    it 'has correct unlock time configuration' do
      expect(User.unlock_in).to eq(15.minutes)
    end

    describe '#remaining_lock_time' do
      context 'when user is not locked' do
        it 'returns 0' do
          expect(user.remaining_lock_time).to eq(0)
        end
      end

      context 'when user is locked' do
        before do
          user.lock_access!
        end

        it 'returns remaining lock time in seconds' do
          expect(user.remaining_lock_time).to be > 0
          expect(user.remaining_lock_time).to be <= 15.minutes.to_i
        end
      end
    end
  end

  describe 'OAuth functionality' do
    describe '.from_omniauth' do
      let(:auth_hash) do
        double('auth_hash',
          provider: 'google_oauth2',
          uid: '123456789',
          info: double('info',
            email: 'oauth@example.com',
            name: 'OAuth User',
            image: 'https://example.com/avatar.jpg'
          )
        )
      end

      context 'when user exists with provider and uid' do
        let!(:existing_user) { create(:user, :with_oauth, email: 'oauth@example.com', provider: 'google_oauth2', uid: '123456789') }

        it 'returns existing user' do
          result = User.from_omniauth(auth_hash)
          expect(result[:user]).to eq(existing_user)
          expect(result[:status]).to eq(:existing)
        end
      end

      context 'when user exists with same email but different provider' do
        let!(:existing_user) { create(:user, email: 'oauth@example.com') }

        it 'updates existing user with OAuth info' do
          result = User.from_omniauth(auth_hash)
          expect(result[:user]).to eq(existing_user)
          expect(result[:status]).to eq(:updated)
          expect(result[:user].provider).to eq('google_oauth2')
          expect(result[:user].uid).to eq('123456789')
        end
      end

      context 'when user does not exist' do
        it 'creates new user' do
          expect {
            result = User.from_omniauth(auth_hash)
            expect(result[:status]).to eq(:new)
            expect(result[:user].email).to eq('oauth@example.com')
            expect(result[:user].provider).to eq('google_oauth2')
            expect(result[:user].uid).to eq('123456789')
          }.to change(User, :count).by(1)
        end
      end
    end
  end
end
