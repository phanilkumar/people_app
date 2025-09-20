require 'rails_helper'

RSpec.describe "OAuth Redirect Functionality", type: :model do
  let(:oauth_data) do
    {
      provider: "google_oauth2",
      uid: "123456789",
      info: {
        email: "newuser@example.com",
        name: "New User",
        image: "https://example.com/avatar.jpg"
      }
    }
  end

  let(:existing_user_data) do
    {
      provider: "google_oauth2",
      uid: "987654321",
      info: {
        email: "existing@example.com",
        name: "Existing User",
        image: "https://example.com/avatar.jpg"
      }
    }
  end

  describe "User.from_omniauth" do
    context "when user doesn't exist" do
      context "and oauth_source is 'signup'" do
        it "creates a new user" do
          expect {
            result = User.from_omniauth(OmniAuth::AuthHash.new(oauth_data), "signup")
            expect(result[:status]).to eq(:new)
            expect(result[:user]).to be_persisted
            expect(result[:user].email).to eq("newuser@example.com")
            expect(result[:user].provider).to eq("google_oauth2")
            expect(result[:user].uid).to eq("123456789")
          }.to change(User, :count).by(1)
        end
      end

      context "and oauth_source is not 'signup'" do
        it "returns not_found status without creating user" do
          expect {
            result = User.from_omniauth(OmniAuth::AuthHash.new(oauth_data), nil)
            expect(result[:status]).to eq(:not_found)
            expect(result[:user]).not_to be_persisted
            expect(result[:user].email).to eq("newuser@example.com")
          }.not_to change(User, :count)
        end
      end
    end

    context "when user exists with same email" do
      let!(:existing_user) { create(:user, email: "existing@example.com") }

      it "updates existing user with OAuth info" do
        result = User.from_omniauth(OmniAuth::AuthHash.new(existing_user_data), nil)
        
        expect(result[:status]).to eq(:updated)
        expect(result[:user]).to eq(existing_user)
        
        existing_user.reload
        expect(existing_user.provider).to eq("google_oauth2")
        expect(existing_user.uid).to eq("987654321")
        expect(existing_user.name).to eq("Existing User")
      end
    end

    context "when user exists with same provider and uid" do
      let!(:oauth_user) { create(:user, :with_oauth, email: "oauth@example.com", provider: "google_oauth2", uid: "123456789") }

      it "returns existing status" do
        result = User.from_omniauth(OmniAuth::AuthHash.new(oauth_data), nil)
        
        expect(result[:status]).to eq(:existing)
        expect(result[:user]).to eq(oauth_user)
      end
    end
  end
end


