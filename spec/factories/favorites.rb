# frozen_string_literal: true

FactoryBot.define do
  factory :favorite do
    user_anon_id { ULID.generate }
    peer_anon_id { ULID.generate }
    removed_at { nil }

    trait :removed do
      removed_at { Time.current }
    end
  end
end
