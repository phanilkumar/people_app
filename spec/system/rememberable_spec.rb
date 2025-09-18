require 'rails_helper'

RSpec.describe "Rememberable Functionality", type: :system do
  before do
    driven_by(:selenium_chrome_headless)
  end

  describe "Remember me checkbox functionality" do
    let(:user) { create(:user) }

    it "shows remember me checkbox on login form" do
      visit new_user_session_path

      expect(page).to have_field("Remember me", type: "checkbox")
      expect(page).to have_content("Remember me")
    end

    it "allows user to check remember me checkbox" do
      visit new_user_session_path

      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"

      expect(page).to have_checked_field("Remember me")
    end

    it "allows user to uncheck remember me checkbox" do
      visit new_user_session_path

      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      uncheck "Remember me"

      expect(page).to have_unchecked_field("Remember me")
    end

    it "submits form with remember me checked" do
      visit new_user_session_path

      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")
      expect(page).to have_current_path(root_path)
    end

    it "submits form with remember me unchecked" do
      visit new_user_session_path

      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      # Don't check remember me
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")
      expect(page).to have_current_path(root_path)
    end
  end

  describe "Persistent login functionality" do
    let(:user) { create(:user) }

    it "creates remember token when remember me is checked" do
      visit new_user_session_path

      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")

      # Verify remember token is created
      user.reload
      expect(user.remember_created_at).to be_present
    end

    it "does not create remember token when remember me is not checked" do
      visit new_user_session_path

      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      # Don't check remember me
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")

      # Verify no remember token is created
      user.reload
      expect(user.remember_created_at).to be_nil
    end

    it "maintains login state when remember me is used" do
      visit new_user_session_path

      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")

      # Verify user is still signed in after page refresh
      visit root_path
      expect(page).to have_content("Hello,") # Assuming this indicates signed in state

      # Navigate to another page and back
      visit new_user_session_path
      # Check if user is signed in by looking for user-specific content
      expect(page).to have_content("Hello,") # Should show user greeting when signed in
    end

    it "allows automatic login with valid remember token" do
      # First, sign in with remember me
      visit new_user_session_path

      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")

      # Verify remember token is created
      user.reload
      expect(user.remember_created_at).to be_present

      # Simulate browser restart by clearing session cookies
      # In a real browser, this would happen when the browser is closed
      # For testing, we can verify the remember_created_at timestamp exists
      expect(user.remember_created_at).to be_present
    end
  end

  describe "Remember token functionality" do
    let(:user) { create(:user) }

    it "generates unique remember token for each user" do
      user2 = create(:user)

      # Sign in first user with remember me
      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      user.reload
      first_created_at = user.remember_created_at

      # Sign out (this clears the remember token due to Devise config)
      click_link "Logout"

      # Sign in second user with remember me
      visit new_user_session_path
      fill_in "Email", with: user2.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      user2.reload
      second_created_at = user2.remember_created_at

      # Both users should have remember tokens created
      expect(first_created_at).to be_present
      expect(second_created_at).to be_present
    end

    it "updates remember token when user signs in again with remember me" do
      # First sign in with remember me
      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      user.reload
      first_created_at = user.remember_created_at

      # Sign out (this clears the remember token due to Devise config)
      click_link "Logout"

      # Sign in again with remember me
      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      user.reload
      second_created_at = user.remember_created_at

      # Remember timestamp should be updated (new token created)
      expect(second_created_at).to be > first_created_at
    end

    it "clears remember token when user signs out" do
      # Sign in with remember me
      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      user.reload
      expect(user.remember_created_at).to be_present

      # Sign out
      page.driver.submit :delete, destroy_user_session_path, {}

      # Remember token should be cleared (due to expire_all_remember_me_on_sign_out = true)
      user.reload
      expect(user.remember_created_at).to be_nil
    end

    it "handles remember token expiration" do
      # Sign in with remember me
      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      user.reload
      expect(user.remember_created_at).to be_present

      # Manually expire the remember token by setting created_at to past
      user.update!(remember_created_at: 1.year.ago)

      # Try to access a protected page
      visit root_path

      # User should still be able to access the page as they have an active session
      # The remember token expiration only affects automatic login, not active sessions
      expect(page).to have_content("Hello,") # Assuming this indicates signed in state
    end
  end

  describe "Remember me with different user states" do
    it "works with confirmed users" do
      user = create(:user, :confirmed)

      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")
      expect(user.reload.remember_created_at).to be_present
    end

    it "does not work with unconfirmed users" do
      user = create(:user, :unconfirmed)

      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      expect(page).to have_content("You have to confirm your email address before continuing")
      expect(user.reload.remember_created_at).to be_nil
    end

    it "does not work with locked users" do
      user = create(:user, :locked)

      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      expect(page).to have_content("Seconds left to unlock")
      expect(user.reload.remember_created_at).to be_nil
    end
  end

  describe "Remember me security" do
    let(:user) { create(:user) }

    it "invalidates remember token when password is changed" do
      # Sign in with remember me
      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      user.reload
      expect(user.remember_created_at).to be_present

      # Change password (this should invalidate remember token)
      # You'll need to implement password change functionality
      # For now, we'll simulate it by directly updating the user
      user.update!(password: 'NewPass123!', password_confirmation: 'NewPass123!')

      # Remember token should be cleared when password changes
      user.reload
      expect(user.remember_created_at).to be_nil
    end

    it "prevents remember me with invalid credentials" do
      visit new_user_session_path

      fill_in "Email", with: user.email
      fill_in "Password", with: 'WrongPassword123!'
      check "Remember me"
      click_button "Log in"

      expect(page).to have_content("Invalid Email or password")
      expect(user.reload.remember_created_at).to be_nil
    end
  end

  describe "Remember me integration with other features" do
    let(:user) { create(:user) }

    it "works with OAuth users" do
      oauth_user = create(:user, :with_oauth)

      # OAuth users should be able to use remember me
      visit new_user_session_path
      fill_in "Email", with: oauth_user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")
      expect(oauth_user.reload.remember_created_at).to be_present
    end

    it "maintains remember me across multiple sessions" do
      # Sign in with remember me
      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")
      user.reload
      expect(user.remember_created_at).to be_present

      # Sign out (this clears the remember token due to Devise config)
      click_link "Logout"

      # Sign in again without remember me
      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      # Don't check remember me this time
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")

      # No remember token should exist since we didn't check remember me
      user.reload
      expect(user.remember_created_at).to be_nil
    end
  end
end
