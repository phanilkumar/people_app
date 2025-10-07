require 'rails_helper'

RSpec.describe "Home routing", type: :routing do
  describe "root path" do
    it "routes to home#index" do
      expect(get: '/').to route_to(controller: 'home', action: 'index')
    end
  end

  describe "home/index path" do
    it "routes to home#index" do
      expect(get: '/home/index').to route_to(controller: 'home', action: 'index')
    end
  end
end
