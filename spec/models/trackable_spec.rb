require 'rails_helper'

RSpec.describe User, type: :model do
  include ActiveSupport::Testing::TimeHelpers
  describe "Trackable functionality" do
    let(:user) { create(:user) }

    describe "trackable fields" do
      it "has all required trackable fields" do
        expect(user).to respond_to(:sign_in_count)
        expect(user).to respond_to(:current_sign_in_at)
        expect(user).to respond_to(:last_sign_in_at)
        expect(user).to respond_to(:current_sign_in_ip)
        expect(user).to respond_to(:last_sign_in_ip)
      end

      it "initializes trackable fields with nil values" do
        expect(user.sign_in_count).to be_nil
        expect(user.current_sign_in_at).to be_nil
        expect(user.last_sign_in_at).to be_nil
        expect(user.current_sign_in_ip).to be_nil
        expect(user.last_sign_in_ip).to be_nil
      end
    end

    describe "trackable validations" do
      it "allows nil values for trackable fields" do
        user.update_columns(
          sign_in_count: nil,
          current_sign_in_at: nil,
          last_sign_in_at: nil,
          current_sign_in_ip: nil,
          last_sign_in_ip: nil
        )
        user.reload

        # Check that the fields were actually set to nil
        expect(user.sign_in_count).to be_nil
        expect(user.current_sign_in_at).to be_nil
        expect(user.last_sign_in_at).to be_nil
        expect(user.current_sign_in_ip).to be_nil
        expect(user.last_sign_in_ip).to be_nil
      end

      it "allows valid integer values for sign_in_count" do
        user.update_column(:sign_in_count, 5)
        user.reload
        expect(user.sign_in_count).to eq(5)
      end

      it "allows valid datetime values for timestamps" do
        user.update_columns(
          current_sign_in_at: Time.current,
          last_sign_in_at: 1.hour.ago
        )
        user.reload
        expect(user.current_sign_in_at).to be_present
        expect(user.last_sign_in_at).to be_present
      end

      it "allows valid IP address strings" do
        user.update_columns(
          current_sign_in_ip: "192.168.1.100",
          last_sign_in_ip: "10.0.0.50"
        )
        user.reload
        expect(user.current_sign_in_ip).to eq("192.168.1.100")
        expect(user.last_sign_in_ip).to eq("10.0.0.50")
      end

      it "allows IPv6 addresses" do
        user.update_column(:current_sign_in_ip, "2001:db8::1")
        user.reload
        expect(user.current_sign_in_ip).to eq("2001:db8::1")
      end
    end

    describe "trackable associations and methods" do
      it "responds to trackable methods" do
        expect(user).to respond_to(:update_tracked_fields!)
        expect(user).to respond_to(:update_tracked_fields)
      end

      it "can update trackable fields manually" do
        travel_to(Time.current) do
          current_time = Time.current

          user.update_columns(
            sign_in_count: 1,
            current_sign_in_at: current_time,
            current_sign_in_ip: "192.168.1.100"
          )

          user.reload
          expect(user.sign_in_count).to eq(1)
          expect(user.current_sign_in_at).to be_within(1.second).of(current_time)
          expect(user.current_sign_in_ip).to eq("192.168.1.100")
        end
      end
    end

    describe "trackable with different user states" do
      it "maintains trackable fields when user is confirmed" do
        user = create(:user, :confirmed, :with_sign_in_history)

        expect(user.sign_in_count).to eq(5)
        expect(user.current_sign_in_at).to be_present
        expect(user.last_sign_in_at).to be_present
        expect(user.current_sign_in_ip).to eq("192.168.1.100")
        expect(user.last_sign_in_ip).to eq("10.0.0.50")
      end

      it "maintains trackable fields when user is locked" do
        user = create(:user, :locked, :with_sign_in_history)

        expect(user.sign_in_count).to eq(5)
        expect(user.current_sign_in_at).to be_present
        expect(user.last_sign_in_at).to be_present
        expect(user.current_sign_in_ip).to eq("192.168.1.100")
        expect(user.last_sign_in_ip).to eq("10.0.0.50")
      end

      it "maintains trackable fields for OAuth users" do
        user = create(:user, :with_oauth, :with_sign_in_history)

        expect(user.sign_in_count).to eq(5)
        expect(user.current_sign_in_at).to be_present
        expect(user.last_sign_in_at).to be_present
        expect(user.current_sign_in_ip).to eq("192.168.1.100")
        expect(user.last_sign_in_ip).to eq("10.0.0.50")
      end
    end

    describe "trackable data integrity" do
      it "preserves trackable data when user is updated" do
        user = create(:user, :with_sign_in_history)
        original_sign_in_count = user.sign_in_count
        original_current_sign_in_at = user.current_sign_in_at

        user.update_column(:name, "Updated Name")

        user.reload
        expect(user.sign_in_count).to eq(original_sign_in_count)
        expect(user.current_sign_in_at).to eq(original_current_sign_in_at)
      end

      it "allows updating trackable fields independently" do
        user = create(:user, :never_signed_in)

        user.update_column(:sign_in_count, 1)
        expect(user.sign_in_count).to eq(1)
        expect(user.current_sign_in_at).to be_nil

        travel_to(Time.current) do
          user.update_column(:current_sign_in_at, Time.current)
          expect(user.current_sign_in_at).to be_present
          expect(user.last_sign_in_at).to be_nil
        end
      end
    end

    describe "trackable edge cases" do
      it "handles very large sign_in_count values" do
        user.update_column(:sign_in_count, 999999)
        user.reload
        expect(user.sign_in_count).to eq(999999)
      end

      it "handles future timestamps" do
        user.update_column(:current_sign_in_at, 1.hour.from_now)
        user.reload
        expect(user.current_sign_in_at).to be > Time.current
      end

      it "handles very old timestamps" do
        user.update_column(:last_sign_in_at, 10.years.ago)
        user.reload
        expect(user.last_sign_in_at).to be < 5.years.ago
      end

      it "handles empty string IP addresses" do
        user.update_column(:current_sign_in_ip, "")
        user.reload
        expect(user.current_sign_in_ip).to eq("")
      end

      it "handles long IP address strings" do
        user.update_column(:current_sign_in_ip, "2001:0db8:85a3:0000:0000:8a2e:0370:7334")
        user.reload
        expect(user.current_sign_in_ip).to eq("2001:0db8:85a3:0000:0000:8a2e:0370:7334")
      end
    end

    describe "trackable with database constraints" do
      it "can save and retrieve trackable data" do
        travel_to(Time.current) do
          current_time = Time.current

          user.update_columns(
            sign_in_count: 3,
            current_sign_in_at: current_time,
            last_sign_in_at: 1.day.ago,
            current_sign_in_ip: "203.0.113.195",
            last_sign_in_ip: "198.51.100.42"
          )

          # Reload from database
          reloaded_user = User.find(user.id)

          expect(reloaded_user.sign_in_count).to eq(3)
          expect(reloaded_user.current_sign_in_at).to be_within(1.second).of(current_time)
          expect(reloaded_user.last_sign_in_at).to be_within(1.second).of(1.day.ago)
          expect(reloaded_user.current_sign_in_ip).to eq("203.0.113.195")
          expect(reloaded_user.last_sign_in_ip).to eq("198.51.100.42")
        end
      end
    end

    describe "trackable factory traits" do
      it "creates user with sign-in history" do
        user = create(:user, :with_sign_in_history)

        expect(user.sign_in_count).to eq(5)
        expect(user.current_sign_in_at).to be_present
        expect(user.last_sign_in_at).to be_present
        expect(user.current_sign_in_ip).to eq("192.168.1.100")
        expect(user.last_sign_in_ip).to eq("10.0.0.50")
      end

      it "creates user who never signed in" do
        user = create(:user, :never_signed_in)

        expect(user.sign_in_count).to eq(0)
        expect(user.current_sign_in_at).to be_nil
        expect(user.last_sign_in_at).to be_nil
        expect(user.current_sign_in_ip).to be_nil
        expect(user.last_sign_in_ip).to be_nil
      end

      it "creates recently signed in user" do
        user = create(:user, :recently_signed_in)

        expect(user.sign_in_count).to eq(1)
        expect(user.current_sign_in_at).to be_present
        expect(user.last_sign_in_at).to be_nil
        expect(user.current_sign_in_ip).to eq("127.0.0.1")
        expect(user.last_sign_in_ip).to be_nil
      end
    end
  end
end
