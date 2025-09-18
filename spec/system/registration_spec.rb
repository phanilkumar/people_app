require 'rails_helper'

RSpec.describe 'Registration System Tests', type: :system do
  before do
    driven_by(:rack_test)
  end

  describe 'Registration form UI' do
    it 'displays the registration form correctly' do
      visit new_user_registration_path

      expect(page).to have_content('Sign up')
      expect(page).to have_field('Email')
      expect(page).to have_field('Password')
      expect(page).to have_field('Password confirmation')
      expect(page).to have_button('Sign up')
      expect(page).to have_link('Log in')
    end

    it 'shows password requirements' do
      visit new_user_registration_path

      expect(page).to have_content('characters minimum')
    end

    it 'has proper form validation attributes' do
      visit new_user_registration_path

      email_field = find_field('Email')
      password_field = find_field('Password')
      password_confirmation_field = find_field('Password confirmation')

      expect(email_field['required']).to be_truthy
      expect(email_field['autocomplete']).to eq('email')
      expect(password_field['required']).to be_truthy
      expect(password_field['autocomplete']).to eq('new-password')
      expect(password_confirmation_field['required']).to be_truthy
      expect(password_confirmation_field['autocomplete']).to eq('new-password')
    end
  end

  describe 'Successful registration flow' do
    it 'allows user to register with valid data' do
      visit new_user_registration_path

      fill_in 'Email', with: 'newuser@example.com'
      fill_in 'Password', with: 'ValidPass123!'
      fill_in 'Password confirmation', with: 'ValidPass123!'

      expect {
        click_button 'Sign up'
      }.to change(User, :count).by(1)

      expect(page).to have_current_path(root_path)
      expect(page).to have_content('A message with a confirmation link has been sent to your email address')
    end

    it 'redirects to sign in page when user is already signed in' do
      user = create(:user)
      login_as(user, scope: :user)

      visit new_user_registration_path

      expect(page).to have_current_path(root_path)
    end
  end

  describe 'Validation error display' do
    it 'shows email validation errors' do
      visit new_user_registration_path

      fill_in 'Email', with: 'invalid-email'
      fill_in 'Password', with: 'ValidPass123!'
      fill_in 'Password confirmation', with: 'ValidPass123!'

      click_button 'Sign up'

      expect(page).to have_content('Email is invalid')
      expect(page).to have_current_path(user_registration_path)
    end

    it 'shows password validation errors' do
      visit new_user_registration_path

      fill_in 'Email', with: 'newuser@example.com'
      fill_in 'Password', with: 'weak'
      fill_in 'Password confirmation', with: 'weak'

      click_button 'Sign up'

      expect(page).to have_content('Password is too short')
      expect(page).to have_content('must contain alpha numeric with special char')
      expect(page).to have_current_path(user_registration_path)
    end

    it 'shows password confirmation mismatch error' do
      visit new_user_registration_path

      fill_in 'Email', with: 'newuser@example.com'
      fill_in 'Password', with: 'ValidPass123!'
      fill_in 'Password confirmation', with: 'DifferentPass123!'

      click_button 'Sign up'

      expect(page).to have_content("Password confirmation doesn't match Password")
      expect(page).to have_current_path(user_registration_path)
    end

    it 'shows multiple validation errors' do
      visit new_user_registration_path

      fill_in 'Email', with: ''
      fill_in 'Password', with: ''
      fill_in 'Password confirmation', with: ''

      click_button 'Sign up'

      expect(page).to have_content("Email can't be blank")
      expect(page).to have_content("Password can't be blank")
      expect(page).to have_current_path(user_registration_path)
    end

    it 'shows duplicate email error' do
      create(:user, email: 'existing@example.com')

      visit new_user_registration_path

      fill_in 'Email', with: 'existing@example.com'
      fill_in 'Password', with: 'ValidPass123!'
      fill_in 'Password confirmation', with: 'ValidPass123!'

      click_button 'Sign up'

      expect(page).to have_content('Email has already been taken')
      expect(page).to have_current_path(user_registration_path)
    end

    it 'shows password format validation errors' do
      visit new_user_registration_path

      fill_in 'Email', with: 'newuser@example.com'
      fill_in 'Password', with: 'validpass123!' # Missing uppercase
      fill_in 'Password confirmation', with: 'validpass123!'

      click_button 'Sign up'

      expect(page).to have_content('must contain alpha numeric with special char')
      expect(page).to have_current_path(user_registration_path)
    end

    it 'shows password length validation errors' do
      visit new_user_registration_path

      fill_in 'Email', with: 'newuser@example.com'
      fill_in 'Password', with: 'Ab1!' # Too short
      fill_in 'Password confirmation', with: 'Ab1!'

      click_button 'Sign up'

      expect(page).to have_content('Password is too short')
      expect(page).to have_current_path(user_registration_path)
    end
  end

  describe 'Form accessibility and UX' do
    it 'maintains form data after validation errors' do
      visit new_user_registration_path

      fill_in 'Email', with: 'newuser@example.com'
      fill_in 'Password', with: 'ValidPass123!'
      fill_in 'Password confirmation', with: 'DifferentPass123!'

      click_button 'Sign up'

      # Form should retain the email value (password fields are cleared for security)
      expect(find_field('Email').value).to eq('newuser@example.com')
      expect(find_field('Password').value).to be_nil
      expect(find_field('Password confirmation').value).to be_nil
    end

    it 'has proper form styling and layout' do
      visit new_user_registration_path

      expect(page).to have_css('.card')
      expect(page).to have_css('.card-header')
      expect(page).to have_css('.card-body')
      expect(page).to have_css('.btn-primary')
      expect(page).to have_css('.form-control')
    end

    it 'includes sign in link for existing users' do
      visit new_user_registration_path

      expect(page).to have_link('Log in', href: new_user_session_path)
    end
  end

  describe 'Edge cases' do
    it 'handles very long email addresses' do
      visit new_user_registration_path

      long_email = 'a' * 100 + '@example.com'
      fill_in 'Email', with: long_email
      fill_in 'Password', with: 'ValidPass123!'
      fill_in 'Password confirmation', with: 'ValidPass123!'

      click_button 'Sign up'

      expect(page).to have_current_path(root_path)
      expect(page).to have_content('A message with a confirmation link has been sent to your email address')
    end

    it 'handles special characters in email' do
      visit new_user_registration_path

      fill_in 'Email', with: 'user+tag@example.com'
      fill_in 'Password', with: 'ValidPass123!'
      fill_in 'Password confirmation', with: 'ValidPass123!'

      click_button 'Sign up'

      expect(page).to have_current_path(root_path)
      expect(page).to have_content('A message with a confirmation link has been sent to your email address')
    end

    it 'handles international characters in email' do
      visit new_user_registration_path

      fill_in 'Email', with: '用户@example.com'
      fill_in 'Password', with: 'ValidPass123!'
      fill_in 'Password confirmation', with: 'ValidPass123!'

      click_button 'Sign up'

      expect(page).to have_current_path(root_path)
      expect(page).to have_content('A message with a confirmation link has been sent to your email address')
    end
  end
end
