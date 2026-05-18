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
