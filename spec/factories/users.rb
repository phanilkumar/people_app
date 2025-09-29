FactoryBot.define do
  sequence :indian_mobile do |n|
    "98#{format('%08d', n)}"
  end

  factory :user do
    email { Faker::Internet.unique.email }
    password { "ValidPass123!" }
    password_confirmation { "ValidPass123!" }
    name { Faker::Name.name }
    confirmed_at { Time.current }
    phone_number { generate(:indian_mobile) }

    trait :unconfirmed do
      confirmed_at { nil }
    end

    trait :locked do
      locked_at { Time.current }
      failed_attempts { 7 }
    end

    trait :confirmed do
      confirmed_at { Time.current }
    end

    trait :with_oauth do
      provider { "google_oauth2" }
      uid { Faker::Number.unique.number(digits: 10).to_s }
    end

    # Factory for testing password validation
    factory :user_with_current_password do
      email { Faker::Internet.unique.email }
      password { "CurrentPass123@" }
      password_confirmation { "CurrentPass123@" }
    end

    # Trackable traits
    trait :with_sign_in_history do
      sign_in_count { 5 }
      current_sign_in_at { 1.hour.ago }
      last_sign_in_at { 1.day.ago }
      current_sign_in_ip { "192.168.1.100" }
      last_sign_in_ip { "10.0.0.50" }
    end

    trait :never_signed_in do
      sign_in_count { 0 }
      current_sign_in_at { nil }
      last_sign_in_at { nil }
      current_sign_in_ip { nil }
      last_sign_in_ip { nil }
    end

    trait :recently_signed_in do
      sign_in_count { 1 }
      current_sign_in_at { 5.minutes.ago }
      last_sign_in_at { nil }
      current_sign_in_ip { "127.0.0.1" }
      last_sign_in_ip { nil }
    end
  end
end
