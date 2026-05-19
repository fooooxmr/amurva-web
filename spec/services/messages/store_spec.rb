# frozen_string_literal: true

require "rails_helper"

RSpec.describe Messages::Store do
  let(:redis) { MockRedis.new }
  let(:conversation_id) { ULID.generate }
  let(:store) { described_class.new(conversation_id, redis: redis) }

  describe "#append" do
    it "stores the payload and sets the short TTL" do
      store.append(sender_anon_id: "A", body: "hi")

      expect(store.recent.last).to include(sender: "A", body: "hi")
      ttl = redis.ttl("conv:#{conversation_id}:messages")
      expect(ttl).to be > 0
      expect(ttl).to be <= described_class::TTL.to_i
    end
  end

  describe "#recent" do
    it "returns an empty array for empty keys" do
      expect(store.recent).to eq([])
    end
  end

  describe "#touch!" do
    it "extends TTL up to ACTIVE_TTL on the existing key" do
      store.append(sender_anon_id: "A", body: "hi")
      redis.expire("conv:#{conversation_id}:messages", 60)

      store.touch!

      ttl = redis.ttl("conv:#{conversation_id}:messages")
      expect(ttl).to be > described_class::TTL.to_i
      expect(ttl).to be <= described_class::ACTIVE_TTL.to_i
    end

    it "is a no-op when the key does not exist" do
      expect { store.touch! }.not_to raise_error
      expect(redis.exists?("conv:#{conversation_id}:messages")).to be_falsey
    end
  end
end
