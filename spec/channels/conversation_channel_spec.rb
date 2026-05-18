# frozen_string_literal: true

require "rails_helper"

RSpec.describe ConversationChannel, type: :channel do
  let(:alice) { create(:user, :onboarded) }
  let(:bob) { create(:user, :onboarded) }
  let(:conversation) do
    a_id, b_id = [ alice.anon_id, bob.anon_id ].minmax
    create(:conversation, peer_a_anon_id: a_id, peer_b_anon_id: b_id)
  end

  before { stub_connection current_user: alice }

  describe "#subscribed" do
    it "streams ConversationChannel payloads for peers" do
      subscribe(conversation_id: conversation.id)

      expect(subscription).to be_confirmed
      expect(subscription).to have_stream_for(conversation)
    end

    it "rejects guests who do not participate" do
      intruder = create(:user, :onboarded)
      stub_connection current_user: intruder

      subscribe(conversation_id: conversation.id)

      expect(subscription).to be_rejected
    end

    it "does not crash when the conversation_id does not exist" do
      subscribe(conversation_id: "missing-conversation-id")

      expect(subscription).to be_rejected
    end

    context "when the conversation is already ended" do
      let(:ended_conversation) do
        a_id, b_id = [ alice.anon_id, bob.anon_id ].minmax
        create(
          :conversation,
          peer_a_anon_id: a_id,
          peer_b_anon_id: b_id,
          ended_at: 1.minute.ago,
          end_reason: "reported"
        )
      end

      it "replays the `ended` event on subscribe (resolves race when End broadcast before subscription)" do
        subscribe(conversation_id: ended_conversation.id)

        expect(subscription).to be_confirmed
        expect(transmissions.last).to eq(
          "event" => "ended",
          "conversation_id" => ended_conversation.id,
          "reason" => "reported"
        )
      end
    end

    context "when the conversation is still active" do
      it "does not transmit a stale `ended` event" do
        subscribe(conversation_id: conversation.id)

        expect(transmissions).to be_empty
      end
    end
  end

  describe "#speak" do
    before { subscribe(conversation_id: conversation.id) }

    it "delegates websocket speech to Messages::Send" do
      redis = Rails.application.config.redis

      freeze_time do
        expect do
          perform(:speak, message: "realtime hi")
        end.to have_broadcasted_to(conversation).from_channel(ConversationChannel).with(
          hash_including(event: "message", sender: alice.anon_id, body: "realtime hi")
        )
      end

      expect(Messages::Store.new(conversation.id, redis: redis).recent.last[:body]).to eq("realtime hi")
    end
  end
end
