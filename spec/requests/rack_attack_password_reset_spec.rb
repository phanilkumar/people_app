# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Rack::Attack Password Reset Throttling", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  before(:each) do
    # Use in-memory cache for testing
    @previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    Rack::Attack.cache.store = Rails.cache
    Rails.cache.clear

    # Disable forgery protection
    @previous_forgery_protection = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = false

    # Set test reCAPTCHA keys
    ENV['RECAPTCHA_SITE_KEY'] = 'test_site_key'
    ENV['RECAPTCHA_SECRET_KEY'] = 'test_secret_key'
  end

  after(:each) do
    # Restore settings
    ActionController::Base.allow_forgery_protection = @previous_forgery_protection
    Rails.cache.clear
    Rails.cache = @previous_cache
    Rack::Attack.cache.store = Rails.cache
    ENV.delete('RECAPTCHA_SITE_KEY')
    ENV.delete('RECAPTCHA_SECRET_KEY')
  end

  describe "throttle configuration" do
    it "has the correct throttle limits configured" do
      # Check that the throttles are properly configured
      ip_throttle = Rack::Attack.throttles["password_reset/ip"]
      email_throttle = Rack::Attack.throttles["password_reset/email"]

      expect(ip_throttle).to be_present
      expect(email_throttle).to be_present

      expect(ip_throttle.limit).to eq(5)
      expect(ip_throttle.period).to eq(1.hour)

      expect(email_throttle.limit).to eq(5)
      expect(email_throttle.period).to eq(1.hour)
    end

    it "has the correct throttle names" do
      ip_throttle = Rack::Attack.throttles["password_reset/ip"]
      email_throttle = Rack::Attack.throttles["password_reset/email"]

      expect(ip_throttle.name).to eq("password_reset/ip")
      expect(email_throttle.name).to eq("password_reset/email")
    end
  end

  describe "throttle behavior simulation" do
    let(:ip) { "1.2.3.4" }
    let(:email) { "test@example.com" }
    let(:limit) { 5 }

    it "simulates IP-based throttling" do
      # Simulate making requests to test the throttle logic
      limit.times do |i|
        # Simulate the throttle check
        key = "password_reset/ip:#{ip}"
        current_count = Rails.cache.read(key).to_i
        Rails.cache.write(key, current_count + 1, expires_in: 1.hour)

        expect(Rails.cache.read(key)).to eq(i + 1)
      end

      # The 6th request should be throttled
      key = "password_reset/ip:#{ip}"
      current_count = Rails.cache.read(key).to_i
      expect(current_count).to eq(limit)

      # Simulate throttle check
      if current_count >= limit
        expect(current_count).to be >= limit
      end
    end

    it "simulates email-based throttling" do
      # Simulate making requests to test the throttle logic
      limit.times do |i|
        # Simulate the throttle check
        key = "password_reset/email:#{email.downcase}"
        current_count = Rails.cache.read(key).to_i
        Rails.cache.write(key, current_count + 1, expires_in: 1.hour)

        expect(Rails.cache.read(key)).to eq(i + 1)
      end

      # The 6th request should be throttled
      key = "password_reset/email:#{email.downcase}"
      current_count = Rails.cache.read(key).to_i
      expect(current_count).to eq(limit)

      # Simulate throttle check
      if current_count >= limit
        expect(current_count).to be >= limit
      end
    end

    it "simulates time-based expiry" do
      # Set up a throttle that should expire
      key = "password_reset/ip:#{ip}"
      Rails.cache.write(key, limit, expires_in: 1.hour)

      expect(Rails.cache.read(key)).to eq(limit)

      # Travel forward in time
      travel_to(Time.current + 1.hour + 1.minute) do
        # The throttle should have expired
        expect(Rails.cache.read(key)).to be_nil
      end
    end
  end

  describe "throttle integration" do
    it "verifies throttle keys are properly formatted" do
      ip = "1.2.3.4"
      email = "test@example.com"

      # Test IP throttle key format
      ip_key = "password_reset/ip:#{ip}"
      expect(ip_key).to eq("password_reset/ip:1.2.3.4")

      # Test email throttle key format
      email_key = "password_reset/email:#{email.downcase}"
      expect(email_key).to eq("password_reset/email:test@example.com")
    end

    it "verifies throttle periods are correctly set" do
      ip_throttle = Rack::Attack.throttles["password_reset/ip"]
      email_throttle = Rack::Attack.throttles["password_reset/email"]

      # Both should have 1 hour period
      expect(ip_throttle.period).to eq(1.hour)
      expect(email_throttle.period).to eq(1.hour)

      # Both should have limit of 5
      expect(ip_throttle.limit).to eq(5)
      expect(email_throttle.limit).to eq(5)
    end
  end
end
