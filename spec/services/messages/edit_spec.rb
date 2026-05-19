# frozen_string_literal: true

require "rails_helper"

RSpec.describe Messages::Edit do
  let(:alice) { create(:user, :onboarded) }
  let(:bob)   { create(:user, :onboarded) }
  let(:conversation) do
    create(:conversation,
           peer_a_anon_id: alice.anon_id,
           peer_b_anon_id: bob.anon_id)
  end
  let(:redis) { MockRedis.new }

  def send_message(sender: alice, body: "первоначальный текст")
    Messages::Send.new(
      conversation_id: conversation.id,
      sender_anon_id: sender.anon_id,
      body: body,
      redis: redis
    ).call
  end

  it "обновляет body в Redis + broadcast'ит message_edited" do
    sent = send_message
    expect do
      described_class.new(
        conversation_id: conversation.id,
        mid: sent.payload[:mid],
        anon_id: alice.anon_id,
        body: "новый текст",
        redis: redis
      ).call
    end.to have_broadcasted_to(conversation).from_channel(ConversationChannel).with(
      hash_including(event: "message_edited", mid: sent.payload[:mid], body: "новый текст")
    )

    msg = Messages::Store.new(conversation.id, redis: redis).recent(viewer_anon_id: alice.anon_id).last
    expect(msg[:body]).to eq("новый текст")
    expect(msg[:edited]).to be true
  end

  it "запрещает редактировать чужое сообщение" do
    sent = send_message(sender: bob)
    result = described_class.new(
      conversation_id: conversation.id,
      mid: sent.payload[:mid],
      anon_id: alice.anon_id,
      body: "underhanded",
      redis: redis
    ).call
    expect(result).not_to be_ok
    expect(result.error).to eq(:forbidden)
  end

  it "запрещает редактировать после истечения окна (15 минут)" do
    sent = send_message
    travel_to(20.minutes.from_now) do
      result = described_class.new(
        conversation_id: conversation.id,
        mid: sent.payload[:mid],
        anon_id: alice.anon_id,
        body: "поздно",
        redis: redis
      ).call
      expect(result).not_to be_ok
      expect(result.error).to eq(:edit_window_expired)
    end
  end

  it "отклоняет пустой body" do
    sent = send_message
    result = described_class.new(
      conversation_id: conversation.id,
      mid: sent.payload[:mid],
      anon_id: alice.anon_id,
      body: "  ",
      redis: redis
    ).call
    expect(result.error).to eq(:blank)
  end
end
