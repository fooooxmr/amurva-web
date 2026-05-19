# frozen_string_literal: true

require "rails_helper"

# Covers `User#matching?` — на нём держится фоновый matching-listener
# в layout (PR feat/background-matching-search). Метод обязан быть
# идемпотентным и не подкидывать ошибок если у юзера ещё нет
# настроения / Redis недоступен.
RSpec.describe User, "#matching?" do
  let(:user) { create(:user, :onboarded, mood: "talk") }
  let(:redis) { Rails.application.config.redis }

  before { redis.del("match:talk:ru") }

  it "is false when the user's anon_id is not in the Redis queue" do
    expect(user.matching?).to be(false)
  end

  it "is true after Matching::Enqueue puts the user into the queue" do
    Matching::Enqueue.new(mood: "talk", user_id: user.anon_id).call

    expect(user.matching?).to be(true)
  end

  it "is false when the user has no mood yet (no queue to check)" do
    moodless = create(:user, mood: nil)
    expect(moodless.matching?).to be(false)
  end

  it "is false after the user has been dequeued" do
    Matching::Enqueue.new(mood: "talk", user_id: user.anon_id).call
    redis.zrem("match:talk:ru", user.anon_id)

    expect(user.matching?).to be(false)
  end
end
