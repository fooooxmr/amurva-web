# frozen_string_literal: true

require "rails_helper"

RSpec.describe Messages::Delete do
  let(:alice) { create(:user, :onboarded) }
  let(:bob)   { create(:user, :onboarded) }
  let(:conversation) do
    create(:conversation,
           peer_a_anon_id: alice.anon_id,
           peer_b_anon_id: bob.anon_id)
  end
  let(:redis) { MockRedis.new }

  def send_message(sender: alice, body: "test")
    Messages::Send.new(
      conversation_id: conversation.id,
      sender_anon_id: sender.anon_id,
      body: body,
      redis: redis
    ).call
  end

  describe "scope=self" do
    it "скрывает сообщение только для current_user, peer всё ещё видит" do
      sent = send_message(sender: bob)
      described_class.new(
        conversation_id: conversation.id,
        mid: sent.payload[:mid],
        anon_id: alice.anon_id,
        scope: "self",
        redis: redis
      ).call

      alice_view = Messages::Store.new(conversation.id, redis: redis).recent(viewer_anon_id: alice.anon_id)
      bob_view   = Messages::Store.new(conversation.id, redis: redis).recent(viewer_anon_id: bob.anon_id)

      expect(alice_view.map { |m| m[:id] }).not_to include(sent.payload[:mid])
      expect(bob_view.map { |m| m[:id] }).to     include(sent.payload[:mid])
    end

    it "scope=self НЕ броадкастит peer'у" do
      sent = send_message(sender: bob)
      expect do
        described_class.new(
          conversation_id: conversation.id,
          mid: sent.payload[:mid],
          anon_id: alice.anon_id,
          scope: "self",
          redis: redis
        ).call
      end.not_to have_broadcasted_to(conversation).from_channel(ConversationChannel)
    end
  end

  describe "scope=all" do
    it "soft-удаляет своё сообщение и broadcast'ит обоим" do
      sent = send_message
      expect do
        described_class.new(
          conversation_id: conversation.id,
          mid: sent.payload[:mid],
          anon_id: alice.anon_id,
          scope: "all",
          redis: redis
        ).call
      end.to have_broadcasted_to(conversation).from_channel(ConversationChannel).with(
        hash_including(event: "message_deleted", scope: "all", mid: sent.payload[:mid])
      )

      view = Messages::Store.new(conversation.id, redis: redis).recent(viewer_anon_id: bob.anon_id)
      target = view.find { |m| m[:id] == sent.payload[:mid] }
      expect(target[:deleted]).to be true
      expect(target[:body]).to eq("")
    end

    it "запрещает удалять для всех чужое сообщение" do
      sent = send_message(sender: bob)
      result = described_class.new(
        conversation_id: conversation.id,
        mid: sent.payload[:mid],
        anon_id: alice.anon_id,
        scope: "all",
        redis: redis
      ).call
      expect(result.error).to eq(:forbidden)
    end

    it "запрещает удалять после истечения окна 1 час" do
      # Симулируем «свежее» сообщение и сразу проверяем границу окна,
      # без travel_to: иначе Redis-TTL делает сообщение невидимым и
      # сервис вернёт :not_found вместо ожидаемого окна-эксепшена.
      send_message
      pm_created = (Messages::Delete::DELETE_ALL_WINDOW + 1.minute).ago
      # Подменим запись в Redis на одну запись с «прошлой» датой.
      key = "conv:#{conversation.id}:messages"
      redis.del(key)
      mid = ULID.generate
      redis.rpush(key, { id: mid, sender: alice.anon_id, body: "old", at: pm_created.iso8601 }.to_json)

      result = described_class.new(
        conversation_id: conversation.id,
        mid: mid,
        anon_id: alice.anon_id,
        scope: "all",
        redis: redis
      ).call

      expect(result).not_to be_ok
      expect(result.error).to eq(:delete_all_window_expired)
    end
  end

  it "отклоняет неизвестный scope" do
    sent = send_message
    result = described_class.new(
      conversation_id: conversation.id,
      mid: sent.payload[:mid],
      anon_id: alice.anon_id,
      scope: "purge",
      redis: redis
    ).call
    expect(result.error).to eq(:invalid_scope)
  end
end
