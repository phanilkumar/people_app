# frozen_string_literal: true

module RackAttackTestHelper
  def reload_rack_attack!
    load Rails.root.join('config/initializers/rack_attack.rb')
    Rack::Attack.cache.store = Rails.cache
  end
end

RSpec.configure do |config|
  config.include RackAttackTestHelper
end



