# frozen_string_literal: true

FactoryBot.define do
  factory :admin_user do
    sequence(:email) { |n| "admin#{n}@amurva.local" }
    password { "password123456" }
    password_confirmation { "password123456" }
  end
end
