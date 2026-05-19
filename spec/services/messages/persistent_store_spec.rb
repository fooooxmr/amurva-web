# frozen_string_literal: true

require "rails_helper"

RSpec.describe Messages::PersistentStore do
  let(:conversation) { create(:conversation, persistent: true) }
  let(:viewer) { conversation.peer_a_anon_id }
  let(:store) { described_class.new(conversation.id) }

  describe "#append" do
    it "stores plaintext bodies encrypted at rest" do
      m = store.append(sender_anon_id: viewer, body: "hi there")

      expect(m.body_ciphertext).to be_present
      expect(m.body_ciphertext).not_to include("hi there")
      expect(m.reload.body).to eq("hi there")
    end

    it "respects expires_at for self-destruct timer" do
      m = store.append(sender_anon_id: viewer, body: "tick", expires_at: 1.hour.from_now)

      expect(m.expires_at).to be_within(5.seconds).of(1.hour.from_now)
    end
  end

  describe "#recent_for" do
    it "returns visible messages chronologically with decrypted bodies" do
      store.append(sender_anon_id: viewer, body: "first")
      travel 1.second do
        store.append(sender_anon_id: conversation.peer_b_anon_id, body: "second")
      end

      messages = store.recent_for(viewer)

      expect(messages.map { |m| m[:body] }).to eq(%w[first second])
      expect(messages.last[:sender]).to eq(conversation.peer_b_anon_id)
    end

    it "skips rows hidden for the current viewer" do
      a = store.append(sender_anon_id: viewer, body: "a")
      store.append(sender_anon_id: viewer, body: "b")
      a.update!(hidden_for: [ viewer ])

      expect(store.recent_for(viewer).map { |m| m[:body] }).to eq(%w[b])
    end

    it "skips expired messages" do
      store.append(sender_anon_id: viewer, body: "gone", expires_at: 1.minute.ago)

      expect(store.recent_for(viewer)).to be_empty
    end

    it "оставляет soft-deleted сообщения как placeholder с :deleted=true (E11.3)" do
      m = store.append(sender_anon_id: viewer, body: "gone")
      m.update!(deleted_at: Time.current, body: nil)

      messages = store.recent_for(viewer)
      expect(messages.length).to eq(1)
      expect(messages.first[:deleted]).to be true
      expect(messages.first[:body]).to eq("")
    end
  end

  describe "#backfill_from_redis" do
    it "persists Redis-only messages with original timestamps" do
      at1 = 2.minutes.ago
      at2 = 1.minute.ago
      redis_messages = [
        { sender: viewer, body: "redis-a", at: at1.iso8601 },
        { sender: conversation.peer_b_anon_id, body: "redis-b", at: at2.iso8601 }
      ]

      store.backfill_from_redis(redis_messages)

      messages = store.recent_for(viewer)
      expect(messages.map { |m| m[:body] }).to eq(%w[redis-a redis-b])
      expect(Time.iso8601(messages.first[:at])).to be_within(2.seconds).of(at1)
    end

    it "skips empty and duplicate entries" do
      at = 1.minute.ago
      store.append(sender_anon_id: viewer, body: "already-here")
      PersistentMessage.last.update!(created_at: at)

      store.backfill_from_redis([
                                  { sender: viewer, body: "", at: at.iso8601 },
                                  { sender: viewer, body: "already-here", at: at.iso8601 }
                                ])

      expect(PersistentMessage.where(conversation_id: conversation.id).count).to eq(1)
    end
  end
end
