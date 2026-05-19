# frozen_string_literal: true

require "rails_helper"

RSpec.describe Favorites::PromoteToPersistent do
  let(:actor) { create(:user, :onboarded) }
  let(:peer)  { create(:user, :onboarded) }
  let!(:conversation) do
    create(
      :conversation,
      peer_a_anon_id: [ actor.anon_id, peer.anon_id ].min,
      peer_b_anon_id: [ actor.anon_id, peer.anon_id ].max
    )
  end

  context "when mutual favorite is established" do
    before do
      Favorite.create!(user_anon_id: actor.anon_id, peer_anon_id: peer.anon_id)
      Favorite.create!(user_anon_id: peer.anon_id, peer_anon_id: actor.anon_id)
    end

    it "flips the conversation to persistent" do
      result = described_class.new(actor_anon_id: actor.anon_id, peer_anon_id: peer.anon_id).call

      expect(result.promoted?).to be true
      expect(conversation.reload.persistent?).to be true
    end

    it "ends the active session with reason='promoted' (chat moves to /favorites)" do
      expect {
        described_class.new(actor_anon_id: actor.anon_id, peer_anon_id: peer.anon_id).call
      }.to change { conversation.reload.ended_at }.from(nil)

      expect(conversation.end_reason).to eq("promoted")
    end

    it "backfills the existing Redis transcript" do
      redis_store = Messages::Store.new(conversation.id)
      redis_store.append(sender_anon_id: actor.anon_id, body: "hi")
      redis_store.append(sender_anon_id: peer.anon_id, body: "hey")

      described_class.new(actor_anon_id: actor.anon_id, peer_anon_id: peer.anon_id).call

      bodies = Messages::PersistentStore.new(conversation.id)
                                        .recent_for(actor.anon_id)
                                        .map { |m| m[:body] }
      expect(bodies).to eq(%w[hi hey])
    end

    it "is idempotent on a conversation already marked persistent" do
      conversation.update!(persistent: true)
      result = described_class.new(actor_anon_id: actor.anon_id, peer_anon_id: peer.anon_id).call

      expect(result.promoted?).to be false
      expect(result.conversation).to eq(conversation)
    end
  end

  context "when only one side favorited" do
    before do
      Favorite.create!(user_anon_id: actor.anon_id, peer_anon_id: peer.anon_id)
    end

    it "does not promote" do
      result = described_class.new(actor_anon_id: actor.anon_id, peer_anon_id: peer.anon_id).call

      expect(result.promoted?).to be false
      expect(conversation.reload.persistent?).to be false
    end
  end
end
