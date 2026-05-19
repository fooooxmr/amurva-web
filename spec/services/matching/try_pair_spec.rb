# frozen_string_literal: true

require "rails_helper"

RSpec.describe Matching::TryPair do
  describe "#call" do
    let(:redis) { MockRedis.new }
    let(:mood) { "talk" }
    let!(:user_one) { create(:user, :onboarded) }
    let!(:user_two) { create(:user, :onboarded) }

    before do
      Matching::Enqueue.new(mood: mood, user_id: user_one.anon_id, redis: redis, score: 1).call
      Matching::Enqueue.new(mood: mood, user_id: user_two.anon_id, redis: redis, score: 2).call
    end

    it "pairs two queued users into a Conversation and empties the queue" do
      expect do
        described_class.new(mood: mood, redis: redis).call
      end.to change(Conversation, :count).by(1)

      conversation = Conversation.order(:created_at).last
      peers = Set[conversation.peer_a_anon_id, conversation.peer_b_anon_id]

      expect(peers).to eq(Set[user_one.anon_id, user_two.anon_id])
      expect(conversation.mood).to eq(mood)

      expect(redis.zcard("match:#{mood}:ru")).to eq(0)
    end

    it "sets pairing cooldown keys for both peers" do
      described_class.new(mood: mood, redis: redis).call

      expect(redis.get("match:cooldown:#{user_one.anon_id}")).to eq("1")
      expect(redis.get("match:cooldown:#{user_two.anon_id}")).to eq("1")
      expect(redis.ttl("match:cooldown:#{user_one.anon_id}")).to be_positive
      expect(redis.ttl("match:cooldown:#{user_two.anon_id}")).to be_positive
    end

    it "broadcasts a paired payload to matching streams for both peers" do
      freeze_time do
        described_class.new(mood: mood, redis: redis).call

        conv = Conversation.order(:created_at).last

        [ user_one, user_two ].each do |peer|
          stream = "matching:#{peer.anon_id}"
          payloads = ActionCable.server.pubsub.broadcasts(stream)

          expect(payloads.size).to eq(1)
          decoded = ActiveSupport::JSON.decode(payloads.first)
          expect(decoded.symbolize_keys).to include(event: "paired", conversation_id: conv.id)
        end
      end
    end

    it "returns nil when fewer than two users are available" do
      Matching::Enqueue.new(mood: "quiet", user_id: user_one.anon_id, redis: redis).call

      expect(described_class.new(mood: "quiet", redis: redis).call).to be_nil
      expect(ActionCable.server.pubsub.broadcasts("matching:#{user_one.anon_id}")).to be_blank
    end

    context "language matching" do
      let(:redis) { MockRedis.new }

      it "pairs users only when they share at least one preferred language" do
        ru_user = create(:user, :onboarded, mood: "argue", preferred_languages: [ "ru" ])
        en_user = create(:user, :onboarded, mood: "argue", preferred_languages: [ "en" ])

        Matching::Enqueue.new(
          mood: "argue", user_id: ru_user.anon_id, languages: [ "ru" ], redis: redis, score: 100
        ).call
        Matching::Enqueue.new(
          mood: "argue", user_id: en_user.anon_id, languages: [ "en" ], redis: redis, score: 101
        ).call

        # В `match:argue:ru` сидит только ru_user — пара не соберётся
        # (TryPair требует двоих в той же языковой очереди).
        result = described_class.new(mood: "argue", lang: "ru", redis: redis).call
        expect(result).to be_nil

        # Очередь en_user'а тоже пуста парами — он один в `match:argue:en`.
        result = described_class.new(mood: "argue", lang: "en", redis: redis).call
        expect(result).to be_nil
      end

      it "pairs users with overlapping languages via the shared queue" do
        ru_en = create(:user, :onboarded, mood: "argue", preferred_languages: [ "ru", "en" ])
        ru_only = create(:user, :onboarded, mood: "argue", preferred_languages: [ "ru" ])

        Matching::Enqueue.new(
          mood: "argue", user_id: ru_en.anon_id, languages: [ "ru", "en" ], redis: redis, score: 100
        ).call
        Matching::Enqueue.new(
          mood: "argue", user_id: ru_only.anon_id, languages: [ "ru" ], redis: redis, score: 101
        ).call

        expect do
          described_class.new(mood: "argue", lang: "ru", redis: redis).call
        end.to change(Conversation, :count).by(1)

        # Парный юзер дополнительно должен быть СНЯТ из `match:argue:en`,
        # иначе ru_en снова может быть подобран кем-то в en-очереди.
        expect(redis.zcard("match:argue:en")).to eq(0)
      end
    end

    it "skips peers that are still cooling down when forming the duo" do
      alpha = create(:user, :onboarded)
      beta = create(:user, :onboarded)
      gamma = create(:user, :onboarded)
      lonely_mood = "sad"

      Matching::Enqueue.new(mood: lonely_mood, user_id: beta.anon_id, redis: redis, score: 10).call
      redis.setex("match:cooldown:#{beta.anon_id}", 3_600, "1")

      Matching::Enqueue.new(mood: lonely_mood, user_id: alpha.anon_id, redis: redis, score: 20).call
      Matching::Enqueue.new(mood: lonely_mood, user_id: gamma.anon_id, redis: redis, score: 30).call

      described_class.new(mood: lonely_mood, redis: redis).call

      conversation = Conversation.order(:created_at).last

      peers = Set[conversation.peer_a_anon_id, conversation.peer_b_anon_id]
      expect(peers).to eq(Set[alpha.anon_id, gamma.anon_id])

      remaining = redis.zrange("match:#{lonely_mood}:ru", 0, -1)
      expect(remaining).to eq([ beta.anon_id ])
    end
  end
end
