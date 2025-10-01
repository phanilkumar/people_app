# frozen_string_literal: true

require 'rails_helper'
require 'ostruct'

RSpec.describe 'Rack::Attack logins/ip throttle', type: :request do
  include ActiveSupport::Testing::TimeHelpers

  before do
    # Use in-memory cache so throttles work in test
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    Rails.cache.clear
    Rack::Attack.cache.store = Rails.cache

    # Neutralize unrelated blocklists and adaptive failed-login throttle noise
    ClimateControl.modify RACK_ATTACK_BLOCKED_IPS: '', RACK_ATTACK_BLOCK_COUNTRIES: '' do
      allow(GeoIpService).to receive(:lookup).and_return(OpenStruct.new(country: ''))
      reload_rack_attack!
    end
  end

  after do
    Rails.cache.clear
  end

  let(:login_path) { user_session_path }
  let(:ip) { '5.5.5.5' }

  def post_login(email:)
    post login_path,
         params: { user: { email: email, password: 'WrongPassword!23' } },
         headers: { 'REMOTE_ADDR' => ip }
  end

  it 'throttles after 20 login attempts per IP within one minute' do
    # Vary the email to avoid triggering the ip+account throttle; we want only logins/ip
    20.times do |n|
      post_login(email: "user#{n}@example.com")
      expect([ 200, 401, 302, 303 ]).to include(response.status)
    end

    # 21st attempt within the window should be throttled.
    post_login(email: 'another@example.com')
    # Handler converts 429 into a 302 to /users/sign_in with flash
    expect(response.status).to eq(302)
    expect(response.headers['Location']).to match(%r{/users/sign_in$})

    # After the period passes, requests should be allowed again
    travel 61.seconds do
      post_login(email: 'later@example.com')
      expect([ 200, 401, 302, 303 ]).to include(response.status)
    end
  end
end
