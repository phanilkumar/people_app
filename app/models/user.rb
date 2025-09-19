class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :confirmable, :timeoutable, :trackable, :omniauthable, :lockable,
         omniauth_providers: [ :google_oauth2 ]

  # Lockable configuration
  # Lock account after 7 failed attempts
  # Lock for 15 minutes (900 seconds)
  def self.maximum_attempts
    7
  end

  def self.unlock_in
    15.minutes
  end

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

  # Additional validation for nil/blank passwords (only for edge case testing)
  validate :password_not_nil_or_blank, if: :should_validate_nil_password?

  # Additional validation for password confirmation (only for edge case testing)
  validate :password_confirmation_not_nil, if: :should_validate_nil_confirmation?

  private

  # Helper method to determine if we should validate nil password
  def should_validate_nil_password?
    # Only validate nil passwords in test scenarios or when explicitly setting to nil
    # Skip for OAuth users and normal user creation
    return false if provider.present? # Skip for OAuth users
    return false if new_record? && !password.nil? # Skip for new records with valid passwords

    # Only validate when password is explicitly set to nil
    password.nil?
  end

  # Helper method to determine if we should validate nil confirmation
  def should_validate_nil_confirmation?
    # Only validate nil confirmation in test scenarios
    # Skip for OAuth users and normal user creation
    return false if provider.present? # Skip for OAuth users
    return false if new_record? && password_confirmation.present? # Skip for new records with valid confirmation

    # Only validate when password is present but confirmation is nil
    password.present? && password_confirmation.nil?
  end

  # Validate that password is not nil or blank when it should be present
  def password_not_nil_or_blank
    # Only validate if we're explicitly setting password to nil/blank
    # This catches edge cases where password is set to nil
    if password.nil? || password.blank?
      errors.add(:password, "can't be blank")
    end
  end

  # Validate that password confirmation is not nil when password is present
  def password_confirmation_not_nil
    # Only validate if password is present but confirmation is nil
    if password.present? && password_confirmation.nil?
      errors.add(:password_confirmation, "doesn't match Password")
    end
  end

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

    # Check if we should create a new user or return not_found
    if oauth_source == "signup"
      # Create new user only when coming from signup page
      user = create! do |user|
        user.email = auth.info.email
        # Generate a valid password that meets our requirements
        user.password = "OAuth#{Devise.friendly_token[0, 10]}123!"
        user.name = auth.info.name
        user.image = auth.info.image
        user.provider = auth.provider
        user.uid = auth.uid
        # Skip email confirmation for OAuth users
        user.skip_confirmation!
      end
      return { user: user, status: :new }
    else
      # User doesn't exist and not coming from signup - return not_found
      # Create a temporary user object for the session data
      temp_user = new(
        email: auth.info.email,
        name: auth.info.name,
        image: auth.info.image,
        provider: auth.provider,
        uid: auth.uid
      )
      return { user: temp_user, status: :not_found }
    end
  end
end
