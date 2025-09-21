require "rails_helper"

RSpec.describe "Devise lockable flow", type: :feature do
  let!(:user) do
    User.find_or_create_by!(email: "locktest@example.com") do |u|
      u.password = "Password123!"
      u.password_confirmation = "Password123!"
      u.name = "Lock Test"
      u.confirmed_at = Time.current
    end
  end

  def attempt_login(password: "WrongPass123!")
    visit new_user_session_path
    fill_in "Email", with: user.email
    fill_in "Password", with: password
    click_button "Log in"
  end

  it "shows warnings on 6th and 7th attempts and locks on 8th" do
    user.update_columns(failed_attempts: 0, locked_at: nil, unlock_token: nil)

    5.times { attempt_login }
    expect(page).not_to have_css(".alert.alert-warning")
    expect(page).not_to have_text("remaining before account lockout")

    # 6th attempt -> 2 remaining
    attempt_login
    expect(page).to have_css(".alert.alert-warning", text: "2 attempts remaining")

    # 7th attempt -> 1 remaining
    attempt_login
    expect(page).to have_css(".alert.alert-warning", text: "1 attempt remaining")

    # 8th attempt -> locked
    attempt_login
    expect(page).to have_css(
      ".alert.alert-danger",
      text: "Your account is locked for 15 minutes. An email has been sent with unlock instructions."
    )

    user.reload
    expect(user.access_locked?).to be(true)
  end
end


