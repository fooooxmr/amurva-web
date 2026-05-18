# frozen_string_literal: true

FactoryBot.define do
  factory :user do
    anon_id { ULID.generate }
    sequence(:nickname) { |n| "Nickname#{n}" }
    nickname_seed { rand(999_999) }
    locale { "ru" }
    age_confirmed { false }
    interest_tags { [] }

    trait :onboarded do
      age_confirmed { true }
      age_confirmed_at { Time.current }
      mood { "talk" }
    end
  end
end
