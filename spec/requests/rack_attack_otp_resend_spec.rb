# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Rack::Attack OTP Resend Throttling", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  before(:each) do
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    Rack::Attack.cache.store = Rails.cache
    Rails.cache.clear

    ActionController::Base.allow_forgery_protection = false
  end

  after(:each) do
    Rails.cache.clear
  end

  let!(:user) { create(:user, phone_number: '+919876543210') }
  let(:resend_path) { resend_phone_otp_path }

  describe "IP-based throttling" do
    it "allows up to 10 resends per hour from the same IP" do
      # Simulate session
      session_params = { pending_phone_user_id: user.id }

      10.times do
        post resend_path, params: {}, session: session_params,
          headers: { 'REMOTE_ADDR' => '1.2.3.4' }
        expect(response.status).to be_between(200, 302)
      end

      # 11th request should be throttled
      post resend_path, params: {}, session: session_params,
        headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      expect(response.status).to eq(429)
    end

    it "allows resends from different IPs independently" do
      session_params = { pending_phone_user_id: user.id }

      # First IP hits limit
      10.times do
        post resend_path, params: {}, session: session_params,
          headers: { 'REMOTE_ADDR' => '1.2.3.4' }
        expect(response.status).to be_between(200, 302)
      end

      # Second IP should still work
      post resend_path, params: {}, session: session_params,
        headers: { 'REMOTE_ADDR' => '5.6.7.8' }
      expect(response.status).to be_between(200, 302)
    end
  end

  describe "phone number throttling" do
    it "limits resends per phone number regardless of IP" do
      session_params = { pending_phone_user_id: user.id }

      # Use different IPs but same phone number
      5.times do |i|
        post resend_path, params: {}, session: session_params,
          headers: { 'REMOTE_ADDR' => "1.2.3.#{i}" }
        expect(response.status).to be_between(200, 302)
      end

      # 6th request should be throttled even with different IP
      post resend_path, params: {}, session: session_params,
        headers: { 'REMOTE_ADDR' => '9.9.9.9' }
      expect(response.status).to eq(429)
    end

    it "allows different phone numbers to have separate limits" do
      user2 = create(:user, phone_number: '+919876543211')
      session_params1 = { pending_phone_user_id: user.id }
      session_params2 = { pending_phone_user_id: user2.id }

      # First phone number hits limit
      5.times do
        post resend_path, params: {}, session: session_params1,
          headers: { 'REMOTE_ADDR' => '1.2.3.4' }
        expect(response.status).to be_between(200, 302)
      end

      # Second phone number should still work
      post resend_path, params: {}, session: session_params2,
        headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      expect(response.status).to be_between(200, 302)
    end
  end

  describe "cooldown throttling" do
    it "requires 30 seconds between consecutive resends" do
      session_params = { pending_phone_user_id: user.id }

      post resend_path, params: {}, session: session_params,
        headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      expect(response.status).to be_between(200, 302)

      # Immediate second request should be throttled
      post resend_path, params: {}, session: session_params,
        headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      expect(response.status).to eq(429)

      # After 30 seconds, should work again
      travel 31.seconds do
        post resend_path, params: {}, session: session_params,
          headers: { 'REMOTE_ADDR' => '1.2.3.4' }
        expect(response.status).to be_between(200, 302)
      end
    end

    it "allows immediate resends from different sessions" do
      session_params1 = { pending_phone_user_id: user.id }
      session_params2 = { pending_phone_user_id: user.id }

      # First session
      post resend_path, params: {}, session: session_params1,
        headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      expect(response.status).to be_between(200, 302)

      # Different session should work immediately
      post resend_path, params: {}, session: session_params2,
        headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      expect(response.status).to be_between(200, 302)
    end
  end

  describe "combined throttling scenarios" do
    it "enforces all limits simultaneously" do
      session_params = { pending_phone_user_id: user.id }

      # Should work initially
      post resend_path, params: {}, session: session_params,
        headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      expect(response.status).to be_between(200, 302)

      # Wait for cooldown
      travel 31.seconds

      # Should work again
      post resend_path, params: {}, session: session_params,
        headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      expect(response.status).to be_between(200, 302)
    end

    it "provides appropriate error messages when throttled" do
      session_params = { pending_phone_user_id: user.id }

      # Hit cooldown limit
      post resend_path, params: {}, session: session_params,
        headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      expect(response.status).to be_between(200, 302)

      # Immediate second request should be throttled
      post resend_path, params: {}, session: session_params,
        headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      expect(response.status).to eq(429)

      # Check response body contains throttling message
      response_body = JSON.parse(response.body)
      expect(response_body['error']).to eq('Too Many Requests')
      expect(response_body['message']).to include('Rate limit exceeded')
    end
  end

  describe "edge cases" do
    it "handles missing session gracefully" do
      post resend_path, params: {}, session: {},
        headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      # Should redirect to login due to missing session
      expect(response.status).to eq(302)
    end

    it "handles invalid user ID in session" do
      session_params = { pending_phone_user_id: 99999 }

      post resend_path, params: {}, session: session_params,
        headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      # Should redirect to login due to invalid user
      expect(response.status).to eq(302)
    end

    it "handles malformed requests" do
      session_params = { pending_phone_user_id: user.id }

      # GET request instead of POST
      get resend_path, params: {}, session: session_params,
        headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      expect(response.status).to eq(405) # Method Not Allowed
    end
  end

  describe "environment variable configuration" do
    it "respects custom limits from environment variables" do
      # Temporarily override environment variables
      original_limit = ENV['RACK_ATTACK_OTP_RESEND_IP_LIMIT']
      ENV['RACK_ATTACK_OTP_RESEND_IP_LIMIT'] = '2'

      # Reload Rack::Attack configuration
      Rack::Attack.reset!
      load Rails.root.join('config/initializers/rack_attack.rb')

      session_params = { pending_phone_user_id: user.id }

      # Should allow 2 requests
      2.times do
        post resend_path, params: {}, session: session_params,
          headers: { 'REMOTE_ADDR' => '1.2.3.4' }
        expect(response.status).to be_between(200, 302)
      end

      # 3rd request should be throttled
      post resend_path, params: {}, session: session_params,
        headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      expect(response.status).to eq(429)

      # Restore original value
      ENV['RACK_ATTACK_OTP_RESEND_IP_LIMIT'] = original_limit
    end
  end
end
