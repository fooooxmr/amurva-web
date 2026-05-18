# frozen_string_literal: true

require "rails_helper"

RSpec.describe Matching::Dequeue do
  describe "#call" do
    let(:redis) { MockRedis.new }
    let(:mood) { "flirt" }
    let(:user_id) { ULID.generate }

    before do
      redis.zadd("match:#{mood}:ru", 42.0, user_id)
    end

    it "removes the user from match:{mood}:ru via zrem" do
      described_class.new(mood: mood, user_id: user_id, redis: redis).call

      expect(redis.zscore("match:#{mood}:ru", user_id)).to be_nil
      expect(redis.zcard("match:#{mood}:ru")).to eq(0)
    end
  end
end
