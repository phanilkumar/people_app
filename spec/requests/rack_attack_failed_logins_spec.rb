# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Rack::Attack adaptive failed login throttle', type: :request do
  include ActiveSupport::Testing::TimeHelpers

  before do
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    Rails.cache.clear
    Rack::Attack.cache.store = Rails.cache
  end

  after do
    Rails.cache.clear
  end

  let!(:user) { create(:user, email: 'test@example.com', password: 'Password!23', password_confirmation: 'Password!23', phone_number: '9876543210') }
  let(:login_path) { user_session_path }
  let(:ip) { '7.7.7.7' }

  def post_login(email:, password:, params_key: :user)
    headers = { 'REMOTE_ADDR' => ip }
    params = if params_key == :user
      { user: { email: email, password: password } }
    else
      { email: email, password: password }
    end
    post login_path, params: params, headers: headers
  end

  it 'throttles only after a failed login flag is present' do
    ClimateControl.modify RACK_ATTACK_BLOCKED_IPS: '', RACK_ATTACK_BLOCK_COUNTRIES: '' do
      allow(GeoIpService).to receive(:lookup).and_return(OpenStruct.new(country: ''))
      reload_rack_attack!

      # First failure sets the failure flag via Warden before_failure
      post_login(email: user.email, password: 'wrong')
      expect(response.status).to be_between(200, 401)

      # Subsequent rapid attempts; block on the (limit + 1)th within window
      6.times { post_login(email: user.email, password: 'wrong') }
      expect(response.status).to eq(429)

      # After window passes, attempt allowed again
      travel 21.seconds do
        post_login(email: user.email, password: 'wrong')
        expect(response.status).to be_between(200, 401)
      end
    end
  end

  it 'clears failure flag after successful authentication' do
    ClimateControl.modify RACK_ATTACK_BLOCKED_IPS: '', RACK_ATTACK_BLOCK_COUNTRIES: '' do
      allow(GeoIpService).to receive(:lookup).and_return(OpenStruct.new(country: ''))
      reload_rack_attack!

      post_login(email: user.email, password: 'wrong')
      expect(response.status).to be_between(200, 401)

      # Now succeed; after_authentication hook should clear flag
      post_login(email: user.email, password: 'Password!23')
      expect([200, 302, 303]).to include(response.status)

      # Burst again should not be throttled by failed-logins immediately
      3.times { post_login(email: user.email, password: 'wrong') }
      expect(response.status).to be_between(200, 401)
    end
  end
end


