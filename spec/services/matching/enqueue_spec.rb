# frozen_string_literal: true

require "rails_helper"

RSpec.describe Matching::Enqueue do
  describe "#call" do
    let(:redis) { MockRedis.new }
    let(:user_id) { ULID.generate }

    it "zadds the user to match:{mood}:ru sorted set using the Redis score" do
      freeze_time do
        expected_score = Time.current.to_f

        described_class.new(mood: "quiet", user_id: user_id, redis: redis, score: expected_score).call

        expect(redis.zscore("match:quiet:ru", user_id)).to eq(expected_score)
      end
    end

    it "stores members under mood-specific keys" do
      described_class.new(mood: :argue, user_id: user_id, redis: redis, score: 2.25).call

      expect(redis.zcard("match:argue:ru")).to eq(1)
      expect(redis.zscore("match:argue:ru", user_id)).to eq(2.25)
    end
  end
end
