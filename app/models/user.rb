class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :confirmable, :timeoutable, :trackable, :omniauthable, :lockable,
         omniauth_providers: [ :google_oauth2 ]

  # Use Devise config for lockable settings (no model overrides)
  # Clear remember token when password changes to invalidate remembered sessions
  before_save :clear_remember_token_on_password_change

  # Method to get remaining lock time in seconds
  def remaining_lock_time
    return 0 unless locked_at && access_locked?

    unlock_time = locked_at + self.class.unlock_in
    remaining_seconds = unlock_time - Time.current

    return 0 if remaining_seconds <= 0
    remaining_seconds.to_i
  end

  # Password validation using Devise::Validatable
  validates :password, length: { minimum: 8, maximum: 20 },
            format: {
              with: /\A(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[!@#$%^&*()_+\-=\[\]{};':"\\|,.<>\/?])(?!.*\s)[\x00-\x7F]+\z/,
              message: "must contain alpha numeric with special char"
            },
            if: :password_required?

  # Validate that new password is different from current password
  validate :password_not_same_as_current, if: :password_required?

  # Require name on registration; capture for all types of registrations
  validates :name, presence: true, on: :create
  validates :name, length: { minimum: 1, maximum: 100 }, allow_blank: true
  validates :name, format: { 
    with: /\A[\p{L}\p{M}\s\-'\.]+\z/u, 
    message: "can only contain letters, spaces, hyphens, apostrophes, and periods" 
  }, allow_blank: true, if: -> { name.present? }

  # Normalize phone number before validations so uniqueness checks use the normalized value
  before_validation :normalize_phone_number
  # Normalize email before validations to ensure case-insensitive uniqueness
  before_validation :normalize_email

  # Virtual attribute used by Devise during update_with_password
  attr_accessor :current_password

  # Phone number requirements
  # - Non-OAuth users: required at signup (create)
  # - All users: required on profile updates
  # Accept common Indian formats: 10 digits starting with 6-9, optional +91 or 0 prefix
  validates :phone_number, presence: true, on: :create
  validates :phone_number, presence: true, on: :update
  validates :phone_number, uniqueness: { case_sensitive: false }, allow_nil: true
  # Accept only numericals and '+' symbol
  validates :phone_number,
            format: {
              with: /\A[0-9\+]+\z/,
              message: "may contain only numbers and '+'"
            },
            allow_blank: true
  validates :phone_number,
            format: {
              with: /\A(?:\+91|0)?[6-9]\d{9}\z/,
              message: "must be a valid Indian mobile number"
            },
            allow_blank: true

  # Rely on Devise's update_with_password to enforce current password on updates

  # Remove aggressive nil/blank password validations that block non-password updates

  private
  def clear_remember_token_on_password_change
    if will_save_change_to_encrypted_password?
      self.remember_created_at = nil
    end
  end

  # (Intentionally removed helper methods and validations)

  def password_not_same_as_current
    return unless persisted? && password.present? && encrypted_password.present?
    return if password.blank? || encrypted_password.blank?

    # Only validate if password is actually being changed
    # Skip validation if this is the initial password setting (no encrypted_password_was)
    return unless encrypted_password_was.present?

    # Get the original encrypted password from the database
    # This ensures we're comparing against the actual stored password
    original_encrypted = self.class.find(id).encrypted_password

    # Check if the new password matches the current encrypted password
    if Devise::Encryptor.compare(self.class, original_encrypted, password)
      errors.add(:password, "cannot be the same as your current password")
    end
  end

  def oauth_user?
    provider.present?
  end

  def normalize_phone_number
    return if phone_number.blank?

    digits_only = phone_number.gsub(/\D/, "")
    # Take the last 10 digits to ignore leading country/zero prefixes
    local_ten = digits_only[-10, 10]

    if local_ten&.match?(/\A[6-9]\d{9}\z/)
      self.phone_number = "+91#{local_ten}"
    end
  end

  def normalize_email
    return if email.blank?
    normalized = email.strip.downcase
    self.email = normalized unless email == normalized
  end

  # Method to create user from OAuth data
  # Returns a hash with :user and :status (:existing, :updated, :new, :not_found)
  def self.from_omniauth(auth, oauth_source = nil)
    # First, try to find user by provider and uid
    user = where(provider: auth.provider, uid: auth.uid).first

    if user
      return { user: user, status: :existing }
    end

    # If not found by provider/uid, try to find by email
    user = where(email: auth.info.email).first

    if user
      # Update existing user with OAuth info
      user.update!(
        provider: auth.provider,
        uid: auth.uid,
        name: auth.info.name,
        image: auth.info.image
      )
      return { user: user, status: :updated }
    end

    # If this was triggered from an OAuth sign-up flow, redirect to Devise registration
    # so we can collect required fields like phone number during registration.
    if oauth_source == "signup"
      temp_user = new(
        email: auth.info.email,
        name: auth.info.name,
        image: auth.info.image,
        provider: auth.provider,
        uid: auth.uid
      )
      return { user: temp_user, status: :not_found }
    end

    # Always require completing Devise registration form for first-time OAuth users
    temp_user = new(
      email: auth.info.email,
      name: auth.info.name,
      image: auth.info.image,
      provider: auth.provider,
      uid: auth.uid
    )
    { user: temp_user, status: :not_found }
  end
end
