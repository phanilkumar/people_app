require "rails_helper"

RSpec.describe "Global req/ip throttling", type: :request do
  around do |example|
    # Swap to an in-memory cache so Rack::Attack throttles work in test
    previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    Rack::Attack.cache.store = Rails.cache

    # Ensure a clean slate for counters
    Rails.cache.clear

    # Add a test-only throttle with a very low limit; scope to GET "/" only
    Rack::Attack.throttle("test-req/ip-root", limit: 3, period: 10) do |req|
      req.ip if req.get? && req.path == "/"
    end

    begin
      example.run
    ensure
      # Cleanup the test-only throttle and counters
      Rack::Attack.throttles.delete("test-req/ip-root")
      Rails.cache.clear
      # Restore original cache store
      Rails.cache = previous_cache
      Rack::Attack.cache.store = Rails.cache
    end
  end

  it "redirects to login with flash after limit is reached (handler intercepts 429)" do
    3.times do
      get "/"
      # First three requests should pass (200 or 302 depending on root setup)
      expect([200, 301, 302, 303]).to include(response.status)
    end

    get "/"
    # Our RackAttackHandler intercepts 429 and returns a 302 to sign in
    expect(response.status).to eq(302)
    expect(response.headers["Location"]).to match(%r{/users/sign_in$})

    # Now visit the redirected page explicitly; flash should render there
    get "/users/sign_in"
    expect(response).to have_http_status(200)
    expect(response.body).to include("Too many failed login attempts")
  end
end


