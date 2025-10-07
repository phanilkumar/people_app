# Stub out Devise mailer in test environment to avoid mapping issues
RSpec.configure do |config|
  config.before(:each, type: :request) do
    # Skip Devise confirmation emails in request specs
    allow_any_instance_of(User).to receive(:send_on_create_confirmation_instructions)
    allow_any_instance_of(User).to receive(:send_devise_notification)
  end
end
