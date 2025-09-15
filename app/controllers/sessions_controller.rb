class SessionsController < Devise::SessionsController
  # Override the create action to handle lockable errors with remaining time
  def create
    super do |resource|
      if resource.persisted? && resource.access_locked?
        # User is locked, show remaining time in seconds
        remaining_time = resource.remaining_lock_time
        if remaining_time > 0
          flash[:alert] = "Seconds left to unlock: #{remaining_time}"
        else
          # Account should be unlocked now, try to unlock it
          resource.unlock_access! if resource.access_locked?
        end
      elsif resource.persisted? && !resource.access_locked?
        # Check if user is close to being locked (2 attempts remaining)
        remaining_attempts = User.maximum_attempts - resource.failed_attempts
        if remaining_attempts == 2
          flash[:warning] = "Warning: 2 attempts remaining before account lockout"
        elsif remaining_attempts == 1
          flash[:warning] = "Warning: 1 attempt remaining before account lockout"
        end
      end
    end
  end

  # Override the new action to check if user is locked and show appropriate message
  def new
    super do |resource|
      if params[:user] && params[:user][:email].present?
        user = User.find_by(email: params[:user][:email])
        if user&.access_locked?
          remaining_time = user.remaining_lock_time
          if remaining_time > 0
            flash[:alert] = "Seconds left to unlock: #{remaining_time}"
          end
        elsif user && !user.access_locked?
          # Check if user is close to being locked (2 attempts remaining)
          remaining_attempts = User.maximum_attempts - user.failed_attempts
          if remaining_attempts == 2
            flash[:warning] = "Warning: 2 attempts remaining before account lockout"
          elsif remaining_attempts == 1
            flash[:warning] = "Warning: 1 attempt remaining before account lockout"
          end
        end
      end
    end
  end

  private

  # Override the failure method to show custom locked message with remaining time
  def failure
    if warden_options[:scope] == :user
      user = User.find_by(email: params[:user][:email]) if params[:user] && params[:user][:email].present?
      
      if user&.access_locked?
        remaining_time = user.remaining_lock_time
        if remaining_time > 0
          flash[:alert] = "Seconds left to unlock: #{remaining_time}"
        else
          flash[:alert] = "You are locked for 15 minutes."
        end
      elsif user && !user.access_locked?
        # Check if user is close to being locked (2 attempts remaining)
        remaining_attempts = User.maximum_attempts - user.failed_attempts
        if remaining_attempts == 2
          flash[:warning] = "Warning: 2 attempts remaining before account lockout"
        elsif remaining_attempts == 1
          flash[:warning] = "Warning: 1 attempt remaining before account lockout"
        else
          super
        end
      else
        super
      end
    else
      super
    end
  end
end
