# frozen_string_literal: true

require "rails_helper"

RSpec.describe Favorites::DeleteChat do
  let(:actor) { create(:user, :onboarded) }
  let(:peer)  { create(:user, :onboarded) }
  let!(:conversation) do
    create(
      :conversation,
      peer_a_anon_id: [ actor.anon_id, peer.anon_id ].min,
      peer_b_anon_id: [ actor.anon_id, peer.anon_id ].max,
      persistent: true
    )
  end
  let!(:fav_actor) { Favorite.create!(user_anon_id: actor.anon_id, peer_anon_id: peer.anon_id) }
  let!(:fav_peer)  { Favorite.create!(user_anon_id: peer.anon_id, peer_anon_id: actor.anon_id) }

  before do
    store = Messages::PersistentStore.new(conversation.id)
    store.append(sender_anon_id: actor.anon_id, body: "from actor")
    store.append(sender_anon_id: peer.anon_id, body: "from peer")
  end

  describe "scope: :self" do
    it "hides existing persistent messages for the actor only and soft-deletes the actor's Favorite" do
      result = described_class.new(actor_anon_id: actor.anon_id, peer_anon_id: peer.anon_id, scope: :self).call

      expect(result.ok?).to be true

      visible_to_actor = Messages::PersistentStore.new(conversation.id).recent_for(actor.anon_id)
      visible_to_peer  = Messages::PersistentStore.new(conversation.id).recent_for(peer.anon_id)

      expect(visible_to_actor).to be_empty
      expect(visible_to_peer.map { |m| m[:body] }).to contain_exactly("from actor", "from peer")

      expect(fav_actor.reload.removed_at).to be_present
      expect(fav_peer.reload.removed_at).to be_nil
    end

    it "closes the conversation for both peers (ended_at + persistent=false)" do
      described_class.new(actor_anon_id: actor.anon_id, peer_anon_id: peer.anon_id, scope: :self).call

      expect(conversation.reload.ended_at).to be_present
      expect(conversation.persistent?).to be false
      expect(conversation.end_reason).to eq("ended")
    end

    it "broadcasts an `ended` event so peer's open chat goes read-only" do
      expect {
        described_class.new(actor_anon_id: actor.anon_id, peer_anon_id: peer.anon_id, scope: :self).call
      }.to have_broadcasted_to(conversation).from_channel(ConversationChannel).with(
        hash_including(event: "ended", actor_anon_id: actor.anon_id)
      )
    end
  end

  describe "scope: :all" do
    it "hard-deletes persistent messages, ends the conversation and soft-deletes both favorites" do
      result = described_class.new(actor_anon_id: actor.anon_id, peer_anon_id: peer.anon_id, scope: :all).call

      expect(result.ok?).to be true
      expect(PersistentMessage.where(conversation_id: conversation.id).count).to eq(0)
      expect(conversation.reload.ended_at).to be_present
      expect(conversation.persistent?).to be false
      expect(fav_actor.reload.removed_at).to be_present
      expect(fav_peer.reload.removed_at).to be_present
    end
  end

  describe "invalid input" do
    it "rejects unknown scopes" do
      result = described_class.new(actor_anon_id: actor.anon_id, peer_anon_id: peer.anon_id, scope: :wat).call
      expect(result.error).to eq(:invalid)
    end

    it "returns not_found when no conversation exists" do
      stranger = create(:user, :onboarded)
      result = described_class.new(actor_anon_id: actor.anon_id, peer_anon_id: stranger.anon_id, scope: :self).call
      expect(result.error).to eq(:not_found)
    end
  end
end
