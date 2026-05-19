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
    describe "reply_to (E11.2)" do
      it "прикрепляет reply_to-snapshot (mid + sender + preview) если указан валидный mid" do
        first = described_class.new(
          conversation_id: conversation.id,
          sender_anon_id: bob.anon_id,
          body: "А что вообще нравится?",
          redis: redis
        ).call

        expect do
          described_class.new(
            conversation_id: conversation.id,
            sender_anon_id: alice.anon_id,
            body: "Я обожаю книги.",
            redis: redis,
            reply_to_mid: first.payload[:mid]
          ).call
        end.to have_broadcasted_to(conversation).from_channel(ConversationChannel).with(
          hash_including(
            event: "message",
            body: "Я обожаю книги.",
            reply_to: hash_including(mid: first.payload[:mid], sender: bob.anon_id, preview: "А что вообще нравится?")
          )
        )

        stored = Messages::Store.new(conversation.id, redis: redis).recent.last
        expect(stored[:reply_to]).to include(mid: first.payload[:mid])
      end

      it "молча игнорирует невалидный reply_to_mid (но письмо уходит)" do
        expect do
          described_class.new(
            conversation_id: conversation.id,
            sender_anon_id: alice.anon_id,
            body: "Привет!",
            redis: redis,
            reply_to_mid: ULID.generate
          ).call
        end.to have_broadcasted_to(conversation).from_channel(ConversationChannel).with(
          hash_including(event: "message", body: "Привет!")
        )

        stored = Messages::Store.new(conversation.id, redis: redis).recent.last
        expect(stored[:reply_to]).to be_nil
      end
    end

    it "присваивает стабильный mid и эхом отдаёт его в broadcast (E11 foundation)" do
      expect do
        described_class.new(
          conversation_id: conversation.id,
          sender_anon_id: alice.anon_id,
          body: "Hi",
          redis: redis
        ).call
      end.to have_broadcasted_to(conversation).from_channel(ConversationChannel).with(
        hash_including(event: "message", mid: a_string_matching(/\A[0-9A-Z]{26}\z/))
      )

      stored = Messages::Store.new(conversation.id, redis: redis).recent.last
      expect(stored[:id]).to match(/\A[0-9A-Z]{26}\z/)
    end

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

    it "allows PII payloads after client-side confirm (server does not block)" do
      outcome = described_class.new(
        conversation_id: conversation.id,
        sender_anon_id: alice.anon_id,
        body: "пиши на https://example.com",
        redis: redis
      ).call

      expect(outcome).to be_ok
      expect(Messages::Store.new(conversation.id, redis: redis).recent.last[:body]).to include("example.com")
    end

    it "эскалирует underage self-report: создаёт Report, ban'нит, не сохраняет сообщение" do
      outcome = described_class.new(
        conversation_id: conversation.id,
        sender_anon_id: alice.anon_id,
        body: "мне 15",
        redis: redis
      ).call

      expect(outcome).not_to be_ok
      expect(outcome.error).to eq(:banned)

      expect(Messages::Store.new(conversation.id, redis: redis).recent).to be_empty
      expect(Report.where(target_anon_id: alice.anon_id, reason: "underage_self_report").count).to eq(1)
      expect(alice.reload.banned?).to be true
    end

    it "blocks sentinel threat triggers and does not store the message" do
      outcome = described_class.new(
        conversation_id: conversation.id,
        sender_anon_id: alice.anon_id,
        body: "pet_threat_block_trigger",
        redis: redis
      ).call

      expect(outcome.error).to eq(:blocked)
      expect(Messages::Store.new(conversation.id, redis: redis).recent).to be_empty
      expect(FlaggedMessage.where(conversation_id: conversation.id).count).to eq(1)
    end

    it "bans csam sentinel triggers and marks the sender banned" do
      outcome = described_class.new(
        conversation_id: conversation.id,
        sender_anon_id: alice.anon_id,
        body: "pet_csam_ban_trigger",
        redis: redis
      ).call

      expect(outcome.error).to eq(:banned)
      expect(alice.reload.banned?).to be(true)
    end

    it "flags anti-grooming patterns and warns the peer" do
      # `мне 15 лет` теперь перехватывается раньше — UnderageDetector
      # (более строгая реакция). Anti-grooming ловит ДРУГИЕ паттерны
      # (off-platform contact, photo request). Используем «whatsapp»
      # для проверки именно anti-grooming-флоу.
      expect do
        described_class.new(
          conversation_id: conversation.id,
          sender_anon_id: alice.anon_id,
          body: "давай в whatsapp перейдём",
          redis: redis
        ).call
      end.to have_broadcasted_to(conversation).from_channel(ConversationChannel).with(
        hash_including(
          event: "moderation_warning",
          target: bob.anon_id,
          # E15: peer'у приходит mid сообщения, чтобы UI замаскировал
          # именно его, а не показывал общий баннер.
          mid: a_string_matching(/\A[0-9A-Z]{26}\z/)
        )
      )

      expect(FlaggedMessage.where(conversation_id: conversation.id).count).to eq(1)
    end

    it "signals missing conversations" do
      outcome = described_class.new(conversation_id: ULID.generate, sender_anon_id: alice.anon_id, body: "ping", redis: redis).call

      expect(outcome.error).to eq(:conversation_not_found)
    end

    context "when the conversation is persistent (mutual favorite)" do
      before { conversation.update!(persistent: true) }

      it "dual-writes the encrypted body into persistent_messages" do
        described_class.new(
          conversation_id: conversation.id,
          sender_anon_id: alice.anon_id,
          body: "saved forever",
          redis: redis
        ).call

        rows = PersistentMessage.where(conversation_id: conversation.id)
        expect(rows.count).to eq(1)
        expect(rows.first.body).to eq("saved forever")
      end

      it "applies self_destruct_seconds to expires_at when set" do
        conversation.update!(self_destruct_seconds: 60)

        described_class.new(
          conversation_id: conversation.id,
          sender_anon_id: alice.anon_id,
          body: "tick",
          redis: redis
        ).call

        expect(PersistentMessage.last.expires_at).to be_within(5.seconds).of(60.seconds.from_now)
      end

      it "fans out an unread notification to the peer's personal stream" do
        peer_id = conversation.peer_a_anon_id == alice.anon_id ? conversation.peer_b_anon_id : conversation.peer_a_anon_id

        expect {
          described_class.new(
            conversation_id: conversation.id,
            sender_anon_id: alice.anon_id,
            body: "ping",
            redis: redis
          ).call
        }.to have_broadcasted_to("user:#{peer_id}:notifications").with(
          hash_including(event: "persistent_unread", conversation_id: conversation.id)
        )
      end

      it "still accepts messages after the chat was promoted (ended_at set, persistent=true)" do
        # Это сценарий «второго жизненного цикла» persistent-чата:
        # mutual favorite → ended_at + reason=promoted, но юзеры
        # должны и дальше переписываться через /favorites.
        conversation.update!(ended_at: Time.current, end_reason: "promoted")

        outcome = described_class.new(
          conversation_id: conversation.id,
          sender_anon_id: alice.anon_id,
          body: "post-promote ping",
          redis: redis
        ).call

        expect(outcome).to be_ok
        expect(PersistentMessage.last.body).to eq("post-promote ping")
      end
    end

    it "does NOT fan out an unread notification for ephemeral conversations" do
      peer_id = conversation.peer_a_anon_id == alice.anon_id ? conversation.peer_b_anon_id : conversation.peer_a_anon_id

      expect {
        described_class.new(
          conversation_id: conversation.id,
          sender_anon_id: alice.anon_id,
          body: "ephemeral ping",
          redis: redis
        ).call
      }.not_to have_broadcasted_to("user:#{peer_id}:notifications")
    end

    it "rejects messages once an ephemeral conversation has ended" do
      conversation.update!(ended_at: Time.current, end_reason: "ended")

      outcome = described_class.new(
        conversation_id: conversation.id,
        sender_anon_id: alice.anon_id,
        body: "too late",
        redis: redis
      ).call

      expect(outcome.error).to eq(:conversation_ended)
    end
  end
end
