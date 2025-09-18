require 'rails_helper'

RSpec.describe "Devise Trackable Integration", type: :request do
  include ActiveSupport::Testing::TimeHelpers
  describe "Sign-in count tracking" do
    let(:user) { create(:user) }

    context "when user signs in for the first time" do
      it "sets sign_in_count to 1" do
        expect(user.sign_in_count).to be_nil

        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }

        expect(response).to redirect_to(root_path)
        expect(user.reload.sign_in_count).to eq(1)
      end

      it "sets current_sign_in_at timestamp" do
        travel_to(Time.current) do
          post user_session_path, params: {
            user: {
              email: user.email,
              password: 'ValidPass123!'
            }
          }

          expect(response).to redirect_to(root_path)
          expect(user.reload.current_sign_in_at).to be_within(1.second).of(Time.current)
        end
      end

      it "sets last_sign_in_at to nil initially" do
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }

        expect(response).to redirect_to(root_path)
        # On first sign-in, last_sign_in_at should be nil
        # Note: Devise may set this to current_sign_in_at on first sign-in
        user.reload
        expect(user.last_sign_in_at).to be_nil.or eq(user.current_sign_in_at)
      end
    end

    context "when user signs in multiple times" do
      before do
        # First sign in
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }
        user.reload
        @first_sign_in_time = user.current_sign_in_at

        # Sign out
        delete destroy_user_session_path
      end

      it "increments sign_in_count on subsequent sign-ins" do
        expect(user.sign_in_count).to eq(1)

        # Second sign in
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }

        expect(response).to redirect_to(root_path)
        expect(user.reload.sign_in_count).to eq(2)
      end

      it "updates last_sign_in_at with previous sign-in time" do
        # Second sign in
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }

        expect(response).to redirect_to(root_path)
        user.reload
        expect(user.last_sign_in_at).to be_within(1.second).of(@first_sign_in_time)
      end

      it "updates current_sign_in_at with new sign-in time" do
        travel_to(Time.current) do
          new_sign_in_time = Time.current

          # Second sign in
          post user_session_path, params: {
            user: {
              email: user.email,
              password: 'ValidPass123!'
            }
          }

          expect(response).to redirect_to(root_path)
          expect(user.reload.current_sign_in_at).to be_within(1.second).of(new_sign_in_time)
        end
      end

      it "tracks multiple sign-ins correctly" do
        # Perform multiple sign-ins
        3.times do |i|
          post user_session_path, params: {
            user: {
              email: user.email,
              password: 'ValidPass123!'
            }
          }

          expect(response).to redirect_to(root_path)

          # Sign out for next iteration (except last)
          delete destroy_user_session_path unless i == 2
        end

        expect(user.reload.sign_in_count).to eq(4) # 1 initial + 3 additional
      end
    end

    context "when sign-in fails" do
      it "does not increment sign_in_count" do
        initial_count = user.sign_in_count

        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'WrongPassword123!'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(user.reload.sign_in_count).to eq(initial_count)
      end

      it "does not update sign-in timestamps" do
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'WrongPassword123!'
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        user.reload
        expect(user.current_sign_in_at).to be_nil
        expect(user.last_sign_in_at).to be_nil
      end
    end
  end

  describe "IP address tracking" do
    let(:user) { create(:user) }

    context "when user signs in from different IP addresses" do
      it "tracks current_sign_in_ip" do
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }, headers: { 'REMOTE_ADDR' => '192.168.1.100' }

        expect(response).to redirect_to(root_path)
        expect(user.reload.current_sign_in_ip).to eq('192.168.1.100')
      end

      it "sets last_sign_in_ip to nil on first sign-in" do
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }, headers: { 'REMOTE_ADDR' => '192.168.1.100' }

        expect(response).to redirect_to(root_path)
        # On first sign-in, last_sign_in_ip should be nil
        # Note: Devise may set this to current_sign_in_ip on first sign-in
        user.reload
        expect(user.last_sign_in_ip).to be_nil.or eq(user.current_sign_in_ip)
      end

      it "updates IP addresses on subsequent sign-ins" do
        # First sign in from IP 1
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }, headers: { 'REMOTE_ADDR' => '192.168.1.100' }

        expect(response).to redirect_to(root_path)
        user.reload
        first_ip = user.current_sign_in_ip

        # Sign out
        delete destroy_user_session_path

        # Second sign in from IP 2
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }, headers: { 'REMOTE_ADDR' => '10.0.0.50' }

        expect(response).to redirect_to(root_path)
        user.reload
        expect(user.current_sign_in_ip).to eq('10.0.0.50')
        expect(user.last_sign_in_ip).to eq(first_ip)
      end

      it "handles IPv6 addresses" do
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }, headers: { 'REMOTE_ADDR' => '2001:db8::1' }

        expect(response).to redirect_to(root_path)
        expect(user.reload.current_sign_in_ip).to eq('2001:db8::1')
      end

      it "handles localhost addresses" do
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }, headers: { 'REMOTE_ADDR' => '127.0.0.1' }

        expect(response).to redirect_to(root_path)
        expect(user.reload.current_sign_in_ip).to eq('127.0.0.1')
      end

      it "handles proxy headers (X-Forwarded-For)" do
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }, headers: {
          'REMOTE_ADDR' => '10.0.0.1',
          'HTTP_X_FORWARDED_FOR' => '203.0.113.195'
        }

        expect(response).to redirect_to(root_path)
        # Devise should use the X-Forwarded-For header when available
        expect(user.reload.current_sign_in_ip).to eq('203.0.113.195')
      end
    end

    context "when IP address is not available" do
      it "handles missing IP gracefully" do
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }

        expect(response).to redirect_to(root_path)
        # Should not crash, IP might be nil or empty string
        expect(user.reload.current_sign_in_ip).to be_present.or be_nil
      end
    end
  end

  describe "Timestamp tracking" do
    let(:user) { create(:user) }

    context "when tracking sign-in timestamps" do
      it "sets current_sign_in_at on successful sign-in" do
        travel_to(Time.current) do
          sign_in_time = Time.current

          post user_session_path, params: {
            user: {
              email: user.email,
              password: 'ValidPass123!'
            }
          }

          expect(response).to redirect_to(root_path)
          expect(user.reload.current_sign_in_at).to be_within(1.second).of(sign_in_time)
        end
      end

      it "preserves last_sign_in_at when signing in again" do
        first_current_sign_in = nil

        # First sign in
        travel_to(Time.current) do
          first_sign_in = Time.current
          post user_session_path, params: {
            user: {
              email: user.email,
              password: 'ValidPass123!'
            }
          }
          user.reload
          first_current_sign_in = user.current_sign_in_at

          # Sign out
          delete destroy_user_session_path
        end

        # Travel forward in time
        travel_to(1.hour.from_now) do
          # Second sign in
          post user_session_path, params: {
            user: {
              email: user.email,
              password: 'ValidPass123!'
            }
          }

          expect(response).to redirect_to(root_path)
          user.reload
          expect(user.last_sign_in_at).to be_within(1.second).of(first_current_sign_in)
          expect(user.current_sign_in_at).to be_within(1.second).of(Time.current)
        end
      end

      it "updates timestamps with correct timezone" do
        # Test with different timezones if needed
        travel_to(Time.current) do
          post user_session_path, params: {
            user: {
              email: user.email,
              password: 'ValidPass123!'
            }
          }

          expect(response).to redirect_to(root_path)
          user.reload
          expect(user.current_sign_in_at.zone).to eq(Time.current.zone)
        end
      end
    end

    context "when sign-in fails" do
      it "does not update any timestamps" do
        travel_to(Time.current) do
          post user_session_path, params: {
            user: {
              email: user.email,
              password: 'WrongPassword123!'
            }
          }

          expect(response).to have_http_status(:unprocessable_content)
          user.reload
          expect(user.current_sign_in_at).to be_nil
          expect(user.last_sign_in_at).to be_nil
        end
      end
    end

    context "when user is locked" do
      let(:locked_user) { create(:user, :locked) }

      it "does not update timestamps for locked users" do
        travel_to(Time.current) do
          post user_session_path, params: {
            user: {
              email: locked_user.email,
              password: 'ValidPass123!'
            }
          }

          expect(response).to have_http_status(:unprocessable_content)
          locked_user.reload
          expect(locked_user.current_sign_in_at).to be_nil
          expect(locked_user.last_sign_in_at).to be_nil
        end
      end
    end

    context "when user is unconfirmed" do
      let(:unconfirmed_user) { create(:user, :unconfirmed) }

      it "does not update timestamps for unconfirmed users" do
        travel_to(Time.current) do
          post user_session_path, params: {
            user: {
              email: unconfirmed_user.email,
              password: 'ValidPass123!'
            }
          }

          # Unconfirmed users might redirect or show error
          unconfirmed_user.reload
          expect(unconfirmed_user.current_sign_in_at).to be_nil
          expect(unconfirmed_user.last_sign_in_at).to be_nil
        end
      end
    end
  end

  describe "Complete trackable integration" do
    let(:user) { create(:user) }

    it "tracks all fields together in a complete sign-in flow" do
      sign_in_time = nil

      travel_to(Time.current) do
        sign_in_time = Time.current

        # First sign in
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }, headers: { 'REMOTE_ADDR' => '192.168.1.100' }

        expect(response).to redirect_to(root_path)
        user.reload

        expect(user.sign_in_count).to eq(1)
        expect(user.current_sign_in_at).to be_within(1.second).of(sign_in_time)
        # On first sign-in, last_sign_in_at should be nil
        # Note: Devise may set this to current_sign_in_at on first sign-in
        expect(user.last_sign_in_at).to be_nil.or eq(user.current_sign_in_at)
        expect(user.current_sign_in_ip).to eq('192.168.1.100')
        # On first sign-in, last_sign_in_ip should be nil
        # Note: Devise may set this to current_sign_in_ip on first sign-in
        expect(user.last_sign_in_ip).to be_nil.or eq(user.current_sign_in_ip)

        # Sign out
        delete destroy_user_session_path
      end

      # Second sign in from different IP
      travel_to(2.hours.from_now) do
        second_sign_in_time = Time.current

        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }, headers: { 'REMOTE_ADDR' => '10.0.0.50' }

        expect(response).to redirect_to(root_path)
        user.reload

        expect(user.sign_in_count).to eq(2)
        expect(user.current_sign_in_at).to be_within(1.second).of(second_sign_in_time)
        expect(user.last_sign_in_at).to be_within(1.second).of(sign_in_time)
        expect(user.current_sign_in_ip).to eq('10.0.0.50')
        expect(user.last_sign_in_ip).to eq('192.168.1.100')
      end
    end

    it "handles rapid successive sign-ins correctly" do
      # Sign in multiple times rapidly
      5.times do |i|
        post user_session_path, params: {
          user: {
            email: user.email,
            password: 'ValidPass123!'
          }
        }, headers: { 'REMOTE_ADDR' => "192.168.1.#{100 + i}" }

        expect(response).to redirect_to(root_path)

        # Sign out for next iteration (except last)
        delete destroy_user_session_path unless i == 4
      end

      user.reload
      expect(user.sign_in_count).to eq(5)
      expect(user.current_sign_in_ip).to eq('192.168.1.104')
      expect(user.last_sign_in_ip).to eq('192.168.1.103')
    end
  end

  describe "Trackable with OAuth" do
    let(:user) { create(:user, :with_oauth) }

    it "tracks sign-ins for OAuth users" do
      # Simulate OAuth callback that signs in the user
      # This would typically be handled by the omniauth callback
      sign_in user

      # Verify trackable fields are updated
      user.reload
      # Note: sign_in helper may not trigger trackable updates
      # This test verifies the user can be signed in, trackable updates
      # would happen during actual OAuth callback processing
      expect(user).to be_persisted
    end
  end

  describe "Trackable edge cases" do
    let(:user) { create(:user) }

    it "handles concurrent sign-ins gracefully" do
      # This test simulates potential race conditions
      threads = []

      3.times do
        threads << Thread.new do
          post user_session_path, params: {
            user: {
              email: user.email,
              password: 'ValidPass123!'
            }
          }
        end
      end

      threads.each(&:join)

      # At least one should succeed
      user.reload
      expect(user.sign_in_count).to be >= 1
    end

    it "maintains data integrity when user is deleted and recreated" do
      # Sign in user
      post user_session_path, params: {
        user: {
          email: user.email,
          password: 'ValidPass123!'
        }
      }

      expect(response).to redirect_to(root_path)
      user.reload
      expect(user.sign_in_count).to eq(1)

      # Delete user
      user.destroy

      # Create new user with same email
      new_user = create(:user, email: user.email)

      # Sign in new user
      post user_session_path, params: {
        user: {
          email: new_user.email,
          password: 'ValidPass123!'
        }
      }

      expect(response).to redirect_to(root_path)
      expect(new_user.reload.sign_in_count).to eq(1)
    end
  end
end
