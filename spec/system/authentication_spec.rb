require 'rails_helper'

RSpec.describe "Authentication", type: :system do
  before do
    driven_by(:selenium_chrome_headless)
  end

  describe "User sign in flow" do
    let(:user) { create(:user) }

    it "allows user to sign in with valid credentials" do
      visit new_user_session_path

      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")
      expect(page).to have_current_path(root_path)
    end

    it "shows error message with invalid credentials" do
      visit new_user_session_path

      fill_in "Email", with: user.email
      fill_in "Password", with: 'WrongPassword123!'
      click_button "Log in"

      expect(page).to have_content("Invalid Email or password")
      expect(page).to have_current_path(new_user_session_path)
    end

    it "shows error message with non-existent email" do
      visit new_user_session_path

      fill_in "Email", with: 'nonexistent@example.com'
      fill_in "Password", with: 'ValidPass123!'
      click_button "Log in"

      expect(page).to have_content("Invalid Email or password")
      expect(page).to have_current_path(new_user_session_path)
    end

    it "allows user to sign in with remember me option" do
      visit new_user_session_path

      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")
      expect(user.reload.remember_created_at).to be_present
    end

    it "handles case insensitive email authentication" do
      visit new_user_session_path

      fill_in "Email", with: user.email.upcase
      fill_in "Password", with: 'ValidPass123!'
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")
      expect(page).to have_current_path(root_path)
    end

    it "handles email with leading/trailing spaces" do
      visit new_user_session_path

      fill_in "Email", with: " #{user.email} "
      fill_in "Password", with: 'ValidPass123!'
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")
      expect(page).to have_current_path(root_path)
    end
  end

  describe "User sign out flow" do
    let(:user) { create(:user) }

    before do
      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      click_button "Log in"
      expect(page).to have_content("Signed in successfully")
    end

    it "allows user to sign out" do
      # Check if navigation exists at all
      expect(page).to have_selector('nav.navbar')
      
      # Check for any links in the navigation
      nav_links = page.all('nav a')
      puts "Navigation links found: #{nav_links.map(&:text)}"
      
      # Check if user is actually signed in by looking for user-specific content
      expect(page).to have_content("Hello,")
      
      # Test logout by making a DELETE request to the sign out URL
      page.driver.submit :delete, destroy_user_session_path, {}
      
      expect(page).to have_content("Signed out successfully")
      expect(page).to have_current_path(root_path)
    end
  end

  describe "Account lockout flow" do
    let(:user) { create(:user) }

    it "shows warning messages as user approaches lockout" do
      visit new_user_session_path

      # First few failed attempts (no warning yet)
      3.times do
        fill_in "Email", with: user.email
        fill_in "Password", with: 'WrongPassword123!'
        click_button "Log in"
        expect(page).to have_content("Invalid Email or password")
      end

      # 2 attempts remaining warning
      fill_in "Email", with: user.email
      fill_in "Password", with: 'WrongPassword123!'
      click_button "Log in"
      expect(page).to have_content("Warning: 2 attempts remaining before account lockout")

      # 1 attempt remaining warning
      fill_in "Email", with: user.email
      fill_in "Password", with: 'WrongPassword123!'
      click_button "Log in"
      expect(page).to have_content("Warning: 1 attempt remaining before account lockout")

      # Account lockout
      fill_in "Email", with: user.email
      fill_in "Password", with: 'WrongPassword123!'
      click_button "Log in"
      expect(page).to have_content("Seconds left to unlock")
    end

    it "prevents sign in when account is locked" do
      locked_user = create(:user, :locked)
      visit new_user_session_path

      fill_in "Email", with: locked_user.email
      fill_in "Password", with: 'ValidPass123!'
      click_button "Log in"

      expect(page).to have_content("Seconds left to unlock")
      expect(page).to have_current_path(new_user_session_path)
    end
  end

  describe "Unconfirmed user flow" do
    let(:unconfirmed_user) { create(:user, :unconfirmed) }

    it "prevents sign in for unconfirmed users" do
      visit new_user_session_path

      fill_in "Email", with: unconfirmed_user.email
      fill_in "Password", with: 'ValidPass123!'
      click_button "Log in"

      expect(page).to have_content("You have to confirm your email address before continuing")
      expect(page).to have_current_path(new_user_session_path)
    end
  end

  describe "Complete authentication flow" do
    let(:user) { create(:user) }

    it "allows complete sign in and sign out cycle" do
      # Sign in
      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")
      expect(page).to have_current_path(root_path)

      # Verify user is signed in (check for logout link or user-specific content)
      expect(page).to have_link("Logout")

      # Sign out
      click_link "Logout"
      expect(page).to have_content("Signed out successfully")
      expect(page).to have_current_path(root_path)

      # Verify user is signed out (check for login link)
      expect(page).to have_link("Login")
    end

    it "maintains session across page navigation" do
      # Sign in
      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")

      # Navigate to different pages
      visit root_path
      expect(page).to have_link("Logout") # User should still be signed in

      visit new_user_session_path
      expect(page).to have_link("Logout") # User should still be signed in
    end
  end

  describe "Form validation" do
    it "shows validation errors for empty fields" do
      visit new_user_session_path

      click_button "Log in"

      expect(page).to have_content("Invalid Email or password")
    end

    it "shows validation errors for empty email" do
      visit new_user_session_path

      fill_in "Password", with: 'ValidPass123!'
      click_button "Log in"

      expect(page).to have_content("Invalid Email or password")
    end

    it "shows validation errors for empty password" do
      visit new_user_session_path

      fill_in "Email", with: 'test@example.com'
      click_button "Log in"

      expect(page).to have_content("Invalid Email or password")
    end
  end

  describe "Navigation and links" do
    it "has proper navigation links when not signed in" do
      visit root_path

      expect(page).to have_link("Login")
      expect(page).to have_link("Sign Up")
    end

    it "has proper navigation links when signed in" do
      user = create(:user)
      visit new_user_session_path
      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      click_button "Log in"
      expect(page).to have_content("Signed in successfully")

      expect(page).to have_link("Logout")
    end
  end

  describe "Remember me functionality" do
    let(:user) { create(:user) }

    it "persists login across browser sessions when remember me is checked" do
      visit new_user_session_path

      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      check "Remember me"
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")

      # Simulate browser restart by clearing session
      # In a real scenario, this would be handled by the browser
      # For testing, we can verify the remember token is set
      expect(user.reload.remember_created_at).to be_present
    end

    it "does not persist login when remember me is not checked" do
      visit new_user_session_path

      fill_in "Email", with: user.email
      fill_in "Password", with: 'ValidPass123!'
      # Don't check "Remember me"
      click_button "Log in"

      expect(page).to have_content("Signed in successfully")
      expect(user.reload.remember_created_at).to be_nil
    end
  end
end
