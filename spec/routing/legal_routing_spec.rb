require 'rails_helper'

RSpec.describe "Legal routing", type: :routing do
  describe "terms path" do
    it "routes to legal#terms" do
      expect(get: '/terms').to route_to(controller: 'legal', action: 'terms')
    end
  end

  describe "privacy path" do
    it "routes to legal#privacy" do
      expect(get: '/privacy').to route_to(controller: 'legal', action: 'privacy')
    end
  end
end
