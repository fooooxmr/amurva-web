# frozen_string_literal: true

FactoryBot.define do
  factory :report do
    association :conversation
    reporter_anon_id { ULID.generate }
    target_anon_id { ULID.generate }
    reason { "harassment" }
    status { "pending" }
  end
end
