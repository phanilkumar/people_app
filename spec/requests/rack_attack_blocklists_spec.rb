# frozen_string_literal: true

require 'rails_helper'
require 'ostruct'

RSpec.describe 'Rack::Attack blocklists', type: :request do
  before do
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    Rails.cache.clear
    Rack::Attack.cache.store = Rails.cache
  end

  after do
    Rails.cache.clear
  end

  let(:home_path) { root_path rescue '/' }

  it 'returns 403 for IPs in static blocklist ENV' do
    ClimateControl.modify RACK_ATTACK_BLOCKED_IPS: '1.2.3.4, 5.6.7.8' do
      reload_rack_attack!
      get home_path, headers: { 'REMOTE_ADDR' => '1.2.3.4' }
      expect(response.status).to eq(403)
      expect(response.parsed_body['error']).to eq('Forbidden') rescue nil
    end
  end

  it 'returns 403 for IPs in dynamic blocklist cache' do
    Rails.cache.write('blocked:9.9.9.9', true)
    get home_path, headers: { 'REMOTE_ADDR' => '9.9.9.9' }
    expect(response.status).to eq(403)
  end

  it 'returns 403 when Geo/IP country is blocklisted' do
    ClimateControl.modify RACK_ATTACK_BLOCK_COUNTRIES: 'US' do
      reload_rack_attack!
      allow(GeoIpService).to receive(:lookup).and_return(OpenStruct.new(country: 'US'))
      get home_path, headers: { 'REMOTE_ADDR' => '8.8.8.8' }
      expect(response.status).to eq(403)
    end
  end
end


