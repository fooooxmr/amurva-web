# frozen_string_literal: true

require "rails_helper"

RSpec.describe Presence::Tracker do
  let(:redis) { MockRedis.new }
  let(:user)  { create(:user, :onboarded) }

  describe ".mark_online!" do
    it "creates the presence key with TTL and reports :transitioned the first time" do
      result = described_class.mark_online!(user.anon_id, redis: redis)

      expect(result).to eq(:transitioned)
      expect(redis.exists("presence:user:#{user.anon_id}")).to be_truthy
      ttl = redis.ttl("presence:user:#{user.anon_id}")
      expect(ttl).to be_between(1, described_class::TTL_SECONDS)
    end

    it "reports :refreshed when key already exists" do
      described_class.mark_online!(user.anon_id, redis: redis)

      expect(described_class.mark_online!(user.anon_id, redis: redis)).to eq(:refreshed)
    end

    it "returns :noop for blank anon_id" do
      expect(described_class.mark_online!("", redis: redis)).to eq(:noop)
      expect(described_class.mark_online!(nil, redis: redis)).to eq(:noop)
    end
  end

  describe ".online?" do
    it "returns true after mark_online!" do
      described_class.mark_online!(user.anon_id, redis: redis)
      expect(described_class.online?(user.anon_id, redis: redis)).to be(true)
    end

    it "returns false otherwise" do
      expect(described_class.online?(user.anon_id, redis: redis)).to be(false)
      expect(described_class.online?(nil, redis: redis)).to be(false)
    end
  end

  describe ".mark_offline!" do
    it "removes the presence key" do
      described_class.mark_online!(user.anon_id, redis: redis)
      described_class.mark_offline!(user.anon_id, redis: redis)

      expect(described_class.online?(user.anon_id, redis: redis)).to be(false)
    end
  end

  describe ".touch_last_seen!" do
    it "updates users.last_seen_at when throttle has elapsed" do
      freeze_time = Time.zone.parse("2026-05-19 12:00:00")
      described_class.touch_last_seen!(user, redis: redis, now: freeze_time)

      expect(user.reload.last_seen_at).to be_within(1.second).of(freeze_time)
    end

    it "respects throttle (subsequent calls within 60s do not hit DB)" do
      described_class.touch_last_seen!(user, redis: redis, now: Time.current)
      first_seen_at = user.reload.last_seen_at

      sleep_at = 30.seconds.from_now
      described_class.touch_last_seen!(user, redis: redis, now: sleep_at)

      expect(user.reload.last_seen_at).to be_within(1.second).of(first_seen_at)
    end

    it "no-ops for nil user" do
      expect { described_class.touch_last_seen!(nil, redis: redis) }.not_to raise_error
    end
  end
end
