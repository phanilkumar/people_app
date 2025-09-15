class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :confirmable, :timeoutable, :trackable, :omniauthable, :lockable,
         omniauth_providers: [:google_oauth2]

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

  # Method to create user from OAuth data
  # Returns a hash with :user and :status (:existing, :updated, :new)
  def self.from_omniauth(auth)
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
    
    # Create new user
    user = create! do |user|
      user.email = auth.info.email
      user.password = Devise.friendly_token[0, 20]
      user.name = auth.info.name
      user.image = auth.info.image
      user.provider = auth.provider
      user.uid = auth.uid
      # Skip email confirmation for OAuth users
      user.skip_confirmation!
    end
    
    return { user: user, status: :new }
  end
end
