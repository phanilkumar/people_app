class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :confirmable, :timeoutable, :trackable, :omniauthable, :lockable,
         omniauth_providers: [ :google_oauth2 ]

  # Use Devise config for lockable settings (no model overrides)
  # Clear remember token when password changes to invalidate remembered sessions
  after_update :clear_remember_token_on_password_change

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

  # Remove aggressive nil/blank password validations that block non-password updates

  private
  def clear_remember_token_on_password_change
    if saved_change_to_encrypted_password?
      self.remember_created_at = nil
      # Avoid validations inside callback
      self.class.where(id: id).update_all(remember_created_at: nil)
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

    # Option A: Create new user by default when not found (requires email)
    if auth.info.email.present?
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
      { user: user, status: :new }
    else
      # Missing email: return not_found so the UI can collect it
      # Create a temporary user object for the session data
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
end
