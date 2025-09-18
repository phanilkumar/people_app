FactoryBot.define do
  factory :user do
    email { Faker::Internet.unique.email }
    password { "ValidPass123!" }
    password_confirmation { "ValidPass123!" }
    name { Faker::Name.name }
    confirmed_at { Time.current }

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
  end
end
