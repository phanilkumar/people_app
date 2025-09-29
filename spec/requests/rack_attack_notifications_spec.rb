# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Rack::Attack notifications', type: :request do
  before do
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    Rails.cache.clear
    Rack::Attack.cache.store = Rails.cache
  end

  after do
    Rails.cache.clear
  end

  let(:home_path) { root_path rescue '/' }

  it 'logs on throttle events from built-in subscriber' do
    ClimateControl.modify RACK_ATTACK_REQ_IP_LIMIT: '1', RACK_ATTACK_REQ_IP_PERIOD: '60', RACK_ATTACK_BLOCKED_IPS: '', RACK_ATTACK_BLOCK_COUNTRIES: '' do
      allow(GeoIpService).to receive(:lookup).and_return(OpenStruct.new(country: ''))
      reload_rack_attack!
      expect(Rails.logger).to receive(:warn).at_least(:once)
      get home_path, headers: { 'REMOTE_ADDR' => '6.6.6.6' }
      get home_path, headers: { 'REMOTE_ADDR' => '6.6.6.6' }
      expect(response.status).to eq(429)
    end
  end
end


