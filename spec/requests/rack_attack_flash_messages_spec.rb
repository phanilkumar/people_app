# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Rack::Attack flash messages', type: :request do
  before do
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    Rails.cache.clear
    Rack::Attack.cache.store = Rails.cache
  end

  after do
    Rails.cache.clear
  end

  let(:user) { create(:user) }
  let(:login_params) { { user: { email: user.email, password: 'wrong_password' } } }

  it 'shows flash message when user is blocked by Rack Attack' do
    # Simulate 5 failed login attempts to trigger block
    5.times do
      post '/users/sign_in', params: login_params, headers: { 'REMOTE_ADDR' => '127.0.0.1' }
    end

    # The 6th attempt should be blocked and redirect with flash message
    post '/users/sign_in', params: login_params, headers: { 'REMOTE_ADDR' => '127.0.0.1' }
    
    expect(response).to redirect_to('/users/sign_in')
    follow_redirect!
    
    # Check that the flash message is displayed
    expect(response.body).to include('Too many failed login attempts')
    expect(response.body).to include('Please try again in')
  end

  it 'shows appropriate message for 1 minute remaining' do
    # Set up a blocked state with 1 minute remaining
    cache_key = "failed_login:127.0.0.1:#{user.email.downcase}"
    Rails.cache.write(cache_key, 5, expires_in: 60) # 1 minute
    
    post '/users/sign_in', params: login_params, headers: { 'REMOTE_ADDR' => '127.0.0.1' }
    
    expect(response).to redirect_to('/users/sign_in')
    follow_redirect!
    
    expect(response.body).to include('Too many failed login attempts. Please try again in 1 minute.')
  end

  it 'shows appropriate message for multiple minutes remaining' do
    # Set up a blocked state with 3 minutes remaining
    cache_key = "failed_login:127.0.0.1:#{user.email.downcase}"
    Rails.cache.write(cache_key, 5, expires_in: 180) # 3 minutes
    
    post '/users/sign_in', params: login_params, headers: { 'REMOTE_ADDR' => '127.0.0.1' }
    
    expect(response).to redirect_to('/users/sign_in')
    follow_redirect!
    
    expect(response.body).to include('Too many failed login attempts. Please try again in 3 minutes.')
  end
end
