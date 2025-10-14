module ApplicationHelper
  def generate_random_letters(count)
    letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'
    (0...count).map { letters[rand(letters.length)] }.join
  end
  
  def otp_remaining_time
    return 0 unless session[:otp_data]
    remaining = Time.at(session[:otp_data][:expires_at]) - Time.current
    [remaining.to_i, 0].max
  end
  
  def otp_expired?
    return true unless session[:otp_data]
    Time.current > Time.at(session[:otp_data][:expires_at])
  end
end
