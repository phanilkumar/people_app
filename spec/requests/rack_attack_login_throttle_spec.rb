# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Rack::Attack login throttling', type: :request do
  include ActiveSupport::Testing::TimeHelpers

  before do
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    Rails.cache.clear
    Rack::Attack.cache.store = Rails.cache
    # Neutralize blocklists, adaptive throttle, and GeoIP during this spec
    ENV['RACK_ATTACK_BLOCKED_IPS'] = ''
    ENV['RACK_ATTACK_BLOCK_COUNTRIES'] = ''
    ENV['RACK_ATTACK_FAILED_LOGIN_LIMIT'] = '1000'
    allow(GeoIpService).to receive(:lookup).and_return(OpenStruct.new(country: ''))
    load Rails.root.join('config/initializers/rack_attack.rb')
    Rack::Attack.cache.store = Rails.cache
  end

  after do
    Rails.cache.clear
  end

  let!(:user) { create(:user, email: 'victim@example.com', phone_number: '+919876543210') }
  let(:login_path) { user_session_path }

  def login!(email:, ip:, params_key: :user)
    headers = { 'REMOTE_ADDR' => ip }
    params = if params_key == :user
      { user: { email: email, password: 'wrong-password' } }
    else
      { email: email, password: 'wrong-password' }
    end
    post login_path, params: params, headers: headers
  end

  it 'returns 429 when brute-forcing the same account across rotating IPs' do
    (1..10).each do |n|
      login!(email: user.email, ip: "10.0.0.#{n}")
      expect(response.status).to be_between(200, 401)
    end

    login!(email: user.email, ip: '10.0.0.11')
    expect(response.status).to eq(429)
    expect(response.headers['Retry-After']).to be_present

    travel 61.seconds do
      login!(email: user.email, ip: '10.0.0.12')
      expect(response.status).to be_between(200, 401)
    end
  end

  it 'applies ip+email throttle when params are nested or flat' do
    10.times { login!(email: user.email, ip: '9.9.9.9', params_key: :user) }
    expect(response.status).to be_between(200, 401)
    login!(email: user.email, ip: '9.9.9.9', params_key: :user)
    expect(response.status).to eq(429)

    Rails.cache.clear

    10.times { login!(email: user.email, ip: '8.8.8.8', params_key: :flat) }
    expect(response.status).to be_between(200, 401)
    login!(email: user.email, ip: '8.8.8.8', params_key: :flat)
    expect(response.status).to eq(429)
  end
end
