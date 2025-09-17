require 'rails_helper'

RSpec.describe 'Password Validation Edge Cases', type: :model do
  let(:user) { create(:user_with_current_password) }

  describe 'special character validation' do
    let(:base_password) { 'TestPass123' }

    context 'with various special characters' do
      special_chars = [ '!', '@', '#', '$', '%', '^', '&', '*', '(', ')', '_', '+', '-', '=', '[', ']', '{', '}', ';', ':', '"', '\\', '|', ',', '.', '<', '>', '/', '?' ]

      special_chars.each do |char|
        it "accepts password with #{char} special character" do
          password = base_password + char
          user.password = password
          user.password_confirmation = password
          expect(user).to be_valid, "Password with #{char} should be valid"
        end
      end
    end

    context 'with multiple special characters' do
      it 'accepts password with multiple special characters' do
        user.password = 'TestPass123!@#'
        user.password_confirmation = 'TestPass123!@#'
        expect(user).to be_valid
      end
    end

    context 'with special characters at different positions' do
      it 'accepts special character at the beginning' do
        user.password = '!TestPass123'
        user.password_confirmation = '!TestPass123'
        expect(user).to be_valid
      end

      it 'accepts special character in the middle' do
        user.password = 'Test!Pass123'
        user.password_confirmation = 'Test!Pass123'
        expect(user).to be_valid
      end

      it 'accepts special character at the end' do
        user.password = 'TestPass123!'
        user.password_confirmation = 'TestPass123!'
        expect(user).to be_valid
      end
    end
  end

  describe 'case sensitivity validation' do
    context 'with mixed case letters' do
      it 'accepts password with alternating case' do
        user.password = 'TeStPaSs123!'
        user.password_confirmation = 'TeStPaSs123!'
        expect(user).to be_valid
      end

      it 'accepts password with all uppercase except one lowercase' do
        user.password = 'TESTPASS123!a'
        user.password_confirmation = 'TESTPASS123!a'
        expect(user).to be_valid
      end

      it 'accepts password with all lowercase except one uppercase' do
        user.password = 'testpass123!A'
        user.password_confirmation = 'testpass123!A'
        expect(user).to be_valid
      end
    end
  end

  describe 'number validation' do
    context 'with various number positions' do
      it 'accepts number at the beginning' do
        user.password = '1TestPass!'
        user.password_confirmation = '1TestPass!'
        expect(user).to be_valid
      end

      it 'accepts number in the middle' do
        user.password = 'Test1Pass!'
        user.password_confirmation = 'Test1Pass!'
        expect(user).to be_valid
      end

      it 'accepts number at the end' do
        user.password = 'TestPass!1'
        user.password_confirmation = 'TestPass!1'
        expect(user).to be_valid
      end

      it 'accepts multiple numbers' do
        user.password = 'Test123Pass!'
        user.password_confirmation = 'Test123Pass!'
        expect(user).to be_valid
      end
    end
  end

  describe 'length boundary testing' do
    context 'at minimum length (8 characters)' do
      it 'accepts exactly 8 characters' do
        user.password = 'Test1!ab'
        user.password_confirmation = 'Test1!ab'
        expect(user).to be_valid
      end

      it 'rejects 7 characters' do
        user.password = 'Test1!'
        user.password_confirmation = 'Test1!'
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('is too short (minimum is 8 characters)')
      end
    end

    context 'at maximum length (20 characters)' do
      it 'accepts exactly 20 characters' do
        user.password = 'Test1234567890!a'
        user.password_confirmation = 'Test1234567890!a'
        expect(user).to be_valid
      end

      it 'rejects 21 characters' do
        user.password = 'Test1234567890!abcdef'
        user.password_confirmation = 'Test1234567890!abcdef'
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('is too long (maximum is 20 characters)')
      end
    end
  end

  describe 'password change validation edge cases' do
    let(:current_password) { 'CurrentPass123@' }
    let(:user_with_password) { create(:user, password: current_password, password_confirmation: current_password) }

    before do
      user_with_password # Create the user with password
    end

    context 'with similar but different passwords' do
      it 'accepts password with different case' do
        user_with_password.password = 'cURRENTpASS123@'
        user_with_password.password_confirmation = 'cURRENTpASS123@'
        expect(user_with_password).to be_valid
      end

      it 'accepts password with different special character' do
        user_with_password.password = 'CurrentPass123!'
        user_with_password.password_confirmation = 'CurrentPass123!'
        expect(user_with_password).to be_valid
      end

      it 'accepts password with different numbers' do
        user_with_password.password = 'CurrentPass456@'
        user_with_password.password_confirmation = 'CurrentPass456@'
        expect(user_with_password).to be_valid
      end

      it 'accepts password with extra character' do
        user_with_password.password = 'CurrentPass123@x'
        user_with_password.password_confirmation = 'CurrentPass123@x'
        expect(user_with_password).to be_valid
      end

      it 'accepts password with missing character' do
        user_with_password.password = 'CurrentPass12@'
        user_with_password.password_confirmation = 'CurrentPass12@'
        expect(user_with_password).to be_valid
      end
    end

    context 'with exact same password' do
      it 'rejects the exact same password' do
        user_with_password.password = current_password
        user_with_password.password_confirmation = current_password
        expect(user_with_password).not_to be_valid
        expect(user_with_password.errors[:password]).to include('cannot be the same as your current password')
      end
    end
  end

  describe 'ASCII-only validation' do
    context 'with Unicode characters' do
      it 'rejects password with Unicode letters' do
        user.password = 'TëstPäss123!'
        user.password_confirmation = 'TëstPäss123!'
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('must contain alpha numeric with special char')
      end

      it 'rejects password with Unicode numbers' do
        user.password = 'TestPass１２３!'
        user.password_confirmation = 'TestPass１２３!'
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('must contain alpha numeric with special char')
      end

      it 'rejects password with emoji characters' do
        user.password = 'TestPass123!😀'
        user.password_confirmation = 'TestPass123!😀'
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('must contain alpha numeric with special char')
      end

      it 'accepts password with only ASCII characters' do
        user.password = 'TestPass123!'
        user.password_confirmation = 'TestPass123!'
        expect(user).to be_valid
      end
    end
  end

  describe 'whitespace handling' do
    context 'with leading/trailing whitespace' do
      it 'rejects password with leading whitespace' do
        user.password = ' TestPass123!'
        user.password_confirmation = ' TestPass123!'
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('must contain alpha numeric with special char')
      end

      it 'rejects password with trailing whitespace' do
        user.password = 'TestPass123! '
        user.password_confirmation = 'TestPass123! '
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('must contain alpha numeric with special char')
      end

      it 'rejects password with internal whitespace' do
        user.password = 'Test Pass123!'
        user.password_confirmation = 'Test Pass123!'
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include('must contain alpha numeric with special char')
      end
    end
  end

  describe 'empty and nil password handling' do
    context 'with empty password' do
      it 'rejects empty password' do
        user.password = ''
        user.password_confirmation = ''
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include("can't be blank")
      end
    end

    context 'with nil password' do
      it 'rejects nil password' do
        user.password = nil
        user.password_confirmation = nil
        expect(user).not_to be_valid
        expect(user.errors[:password]).to include("can't be blank")
      end
    end
  end

  describe 'password confirmation edge cases' do
    context 'with mismatched confirmation' do
      it 'rejects when confirmation is different' do
        user.password = 'TestPass123!'
        user.password_confirmation = 'DifferentPass123!'
        expect(user).not_to be_valid
        expect(user.errors[:password_confirmation]).to include("doesn't match Password")
      end

      it 'rejects when confirmation is nil' do
        user.password = 'TestPass123!'
        user.password_confirmation = nil
        expect(user).not_to be_valid
        expect(user.errors[:password_confirmation]).to include("doesn't match Password")
      end

      it 'rejects when confirmation is empty' do
        user.password = 'TestPass123!'
        user.password_confirmation = ''
        expect(user).not_to be_valid
        expect(user.errors[:password_confirmation]).to include("doesn't match Password")
      end
    end
  end
end
