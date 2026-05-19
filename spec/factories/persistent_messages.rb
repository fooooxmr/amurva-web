# frozen_string_literal: true

FactoryBot.define do
  factory :persistent_message do
    conversation
    sender_anon_id { ULID.generate }
    kind { "text" }

    transient { plain { "hello" } }

    after(:build) do |m, e|
      m.body = e.plain if m.body_ciphertext.blank?
    end
  end
end
