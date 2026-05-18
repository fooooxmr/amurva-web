# frozen_string_literal: true

require "rails_helper"

RSpec.describe Messages::Send do
  let(:alice) { create(:user, :onboarded) }
  let(:bob) { create(:user, :onboarded) }
  let(:conversation) do
    a_id, b_id = [ alice.anon_id, bob.anon_id ].minmax
    create(:conversation, peer_a_anon_id: a_id, peer_b_anon_id: b_id)
  end
  let(:redis) { MockRedis.new }

  describe "#call" do
    it "appends payloads to Messages::Store and emits the ActionCable broadcast" do
      freeze_time do
        expect do
          described_class.new(
            conversation_id: conversation.id,
            sender_anon_id: alice.anon_id,
            body: "  Hi there  ",
            redis: redis
          ).call
        end.to have_broadcasted_to(conversation).from_channel(ConversationChannel).with(
          hash_including(event: "message", body: "  Hi there  ", sender: alice.anon_id)
        )
      end

      messages = Messages::Store.new(conversation.id, redis: redis).recent
      stored = messages.last

      expect(stored[:body]).to eq("  Hi there  ")
      expect(stored[:sender]).to eq(alice.anon_id)
    end

    it "returns forbidden for strangers and skips persistence" do
      stranger = create(:user, :onboarded)
      outcome = described_class.new(
        conversation_id: conversation.id,
        sender_anon_id: stranger.anon_id,
        body: "hello",
        redis: redis
      ).call

      expect(outcome).not_to be_ok
      expect(outcome.error).to eq(:forbidden)
      expect(Messages::Store.new(conversation.id, redis: redis).recent).to be_empty
    end

    it "rejects blank payloads" do
      outcome = described_class.new(conversation_id: conversation.id, sender_anon_id: alice.anon_id, body: "   ", redis: redis).call

      expect(outcome.error).to eq(:blank)
    end

    it "rejects oversized payloads" do
      oversized = "я" + ("x" * described_class::MAX_BODY_BYTES)

      outcome = described_class.new(
        conversation_id: conversation.id,
        sender_anon_id: alice.anon_id,
        body: oversized,
        redis: redis
      ).call

      expect(outcome.error).to eq(:too_long)
    end

    it "rejects messages flagged by moderation (PII / links)" do
      outcome = described_class.new(
        conversation_id: conversation.id,
        sender_anon_id: alice.anon_id,
        body: "пиши на https://example.com",
        redis: redis
      ).call

      expect(outcome.error).to eq(:warn)
      expect(Messages::Store.new(conversation.id, redis: redis).recent).to be_empty
    end

    it "signals missing conversations" do
      outcome = described_class.new(conversation_id: ULID.generate, sender_anon_id: alice.anon_id, body: "ping", redis: redis).call

      expect(outcome.error).to eq(:conversation_not_found)
    end
  end
end
