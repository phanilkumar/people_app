require 'rails_helper'

RSpec.describe 'Password Change System', type: :system do
  let(:user) { create(:user_with_current_password) }
  let(:current_password) { 'CurrentPass123@' }

  before do
    driven_by(:selenium_chrome_headless)
  end

  describe 'User password change flow' do
    before do
      login_as(user, scope: :user)
    end

    it 'allows user to successfully change password' do
      visit edit_user_registration_path

      expect(page).to have_content('Edit Profile')
      expect(page).to have_field('Current password')

      fill_in 'Current password', with: current_password
      fill_in 'Password', with: 'NewValidPass123!'
      fill_in 'Password confirmation', with: 'NewValidPass123!'

      click_button 'Update'

      expect(page).to have_content('Your account has been updated successfully.')
      expect(page).to have_current_path(root_path)

      # Verify password was actually changed
      user.reload
      expect(user.valid_password?('NewValidPass123!')).to be true
      expect(user.valid_password?(current_password)).to be false
    end

    it 'shows error when current password is incorrect' do
      visit edit_user_registration_path

      fill_in 'Current password', with: 'WrongPassword123!'
      fill_in 'Password', with: 'NewValidPass123!'
      fill_in 'Password confirmation', with: 'NewValidPass123!'

      click_button 'Update'

      expect(page).to have_content('Current password is invalid')
      expect(page).to have_current_path(edit_user_registration_path)
    end

    it 'shows error when trying to use same password' do
      visit edit_user_registration_path

      fill_in 'Current password', with: current_password
      fill_in 'Password', with: current_password
      fill_in 'Password confirmation', with: current_password

      click_button 'Update'

      expect(page).to have_content('cannot be the same as your current password')
      expect(page).to have_current_path(edit_user_registration_path)
    end

    it 'shows error when password confirmation does not match' do
      visit edit_user_registration_path

      fill_in 'Current password', with: current_password
      fill_in 'Password', with: 'NewValidPass123!'
      fill_in 'Password confirmation', with: 'DifferentPass123!'

      click_button 'Update'

      expect(page).to have_content("Password confirmation doesn't match Password")
      expect(page).to have_current_path(edit_user_registration_path)
    end

    it 'shows error for weak passwords' do
      visit edit_user_registration_path

      fill_in 'Current password', with: current_password
      fill_in 'Password', with: 'weak'
      fill_in 'Password confirmation', with: 'weak'

      click_button 'Update'

      expect(page).to have_content('Password')
      expect(page).to have_current_path(edit_user_registration_path)
    end

    it 'shows error for passwords without required character types' do
      visit edit_user_registration_path

      # Test password without uppercase
      fill_in 'Current password', with: current_password
      fill_in 'Password', with: 'lowercase123!'
      fill_in 'Password confirmation', with: 'lowercase123!'

      click_button 'Update'

      expect(page).to have_content('must contain alpha numeric with special char')
      expect(page).to have_current_path(edit_user_registration_path)
    end

    it 'shows error for passwords that are too long' do
      visit edit_user_registration_path

      fill_in 'Current password', with: current_password
      fill_in 'Password', with: 'VeryLongPassword123!Extra'
      fill_in 'Password confirmation', with: 'VeryLongPassword123!Extra'

      click_button 'Update'

      expect(page).to have_content('is too long (maximum is 20 characters)')
      expect(page).to have_current_path(edit_user_registration_path)
    end
  end

  describe 'Password reset flow' do
    it 'allows user to reset password via email' do
      visit new_user_password_path

      expect(page).to have_content('Forgot your password?')

      fill_in 'Email', with: user.email
      click_button 'Send me reset password instructions'

      expect(page).to have_content('If your email address exists in our database, you will receive a password recovery link at your email address in a few minutes.')
      expect(page).to have_current_path(new_user_session_path)

      # Check that email was sent
      expect(ActionMailer::Base.deliveries.count).to eq(1)
      email = ActionMailer::Base.deliveries.last
      expect(email.to).to include(user.email)
      expect(email.subject).to include('Reset password')
    end

    it 'shows error for non-existent email' do
      visit new_user_password_path

      fill_in 'Email', with: 'nonexistent@example.com'
      click_button 'Send me reset password instructions'

      expect(page).to have_content('If your email address exists in our database, you will receive a password recovery link at your email address in a few minutes.')
    end

    context 'when user clicks reset link from email' do
      let(:reset_token) { user.send_reset_password_instructions }

      it 'allows user to set new password' do
        visit edit_user_password_path(reset_password_token: reset_token)

        expect(page).to have_content('Change your password')

        fill_in 'New password', with: 'ResetPass123!'
        fill_in 'Confirm new password', with: 'ResetPass123!'

        click_button 'Change my password'

        expect(page).to have_content('Your password has been changed successfully')
        expect(page).to have_current_path(root_path)

        # Verify password was actually changed
        user.reload
        expect(user.valid_password?('ResetPass123!')).to be true
        expect(user.valid_password?(current_password)).to be false
      end

      it 'shows error for invalid reset token' do
        visit edit_user_password_path(reset_password_token: 'invalid_token')

        expect(page).to have_content('Reset password token is invalid')
      end

      it 'shows error for expired reset token' do
        # Simulate expired token by setting it in the past
        user.update_column(:reset_password_sent_at, 3.hours.ago)

        visit edit_user_password_path(reset_password_token: reset_token)

        expect(page).to have_content('Reset password token has expired')
      end
    end
  end

  describe 'User registration with password validation' do
    it 'allows registration with valid password' do
      visit new_user_registration_path

      fill_in 'Email', with: 'newuser@example.com'
      fill_in 'Password', with: 'ValidPass123!'
      fill_in 'Password confirmation', with: 'ValidPass123!'

      click_button 'Sign up'

      expect(page).to have_content('A message with a confirmation link has been sent to your email address')
    end

    it 'rejects registration with weak password' do
      visit new_user_registration_path

      fill_in 'Email', with: 'newuser@example.com'
      fill_in 'Password', with: 'weak'
      fill_in 'Password confirmation', with: 'weak'

      click_button 'Sign up'

      expect(page).to have_content('Password')
      expect(page).to have_current_path(new_user_registration_path)
    end
  end

  describe 'User login with different passwords' do
    it 'allows login with current password' do
      visit new_user_session_path

      fill_in 'Email', with: user.email
      fill_in 'Password', with: current_password

      click_button 'Log in'

      expect(page).to have_content('Signed in successfully')
    end

    it 'rejects login with old password after password change' do
      # First change the password
      user.password = 'NewValidPass123!'
      user.password_confirmation = 'NewValidPass123!'
      user.save!

      visit new_user_session_path

      fill_in 'Email', with: user.email
      fill_in 'Password', with: current_password

      click_button 'Log in'

      expect(page).to have_content('Invalid Email or password')
    end

    it 'allows login with new password after password change' do
      # First change the password
      user.password = 'NewValidPass123!'
      user.password_confirmation = 'NewValidPass123!'
      user.save!

      visit new_user_session_path

      fill_in 'Email', with: user.email
      fill_in 'Password', with: 'NewValidPass123!'

      click_button 'Log in'

      expect(page).to have_content('Signed in successfully')
    end
  end
end
