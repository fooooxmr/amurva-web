# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Messages edit/delete (E11.3)", type: :request do
  let(:user) { create(:user, :onboarded) }
  let(:peer) { create(:user, :onboarded) }
  let(:conversation) do
    create(:conversation,
           peer_a_anon_id: user.anon_id,
           peer_b_anon_id: peer.anon_id)
  end

  before do
    allow_any_instance_of(ApplicationController).to receive(:anon_id).and_return(user.anon_id)
    allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(user)
  end

  def send_one(body: "первый тест")
    Messages::Send.new(
      conversation_id: conversation.id,
      sender_anon_id: user.anon_id,
      body: body
    ).call
  end

  describe "PATCH /conversations/:id/messages/:mid" do
    it "обновляет свой текст и broadcast'ит message_edited" do
      sent = send_one
      expect do
        patch conversation_message_path(conversation, sent.payload[:mid]),
              params: { body: "новый текст" }
      end.to have_broadcasted_to(conversation).from_channel(ConversationChannel)
      expect(response).to have_http_status(:ok)
    end

    it "404 если mid не найден" do
      patch conversation_message_path(conversation, ULID.generate),
            params: { body: "x" }
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "DELETE /conversations/:id/messages/:mid" do
    it "scope=self прячет сообщение от current_user" do
      sent = send_one
      delete conversation_message_path(conversation, sent.payload[:mid]),
             params: { scope: "self" }
      expect(response).to have_http_status(:ok)
    end

    it "scope=all soft-удаляет и broadcast'ит обоим" do
      sent = send_one
      expect do
        delete conversation_message_path(conversation, sent.payload[:mid]),
               params: { scope: "all" }
      end.to have_broadcasted_to(conversation).from_channel(ConversationChannel).with(
        hash_including(event: "message_deleted", scope: "all")
      )
      expect(response).to have_http_status(:ok)
    end
  end
end
