# frozen_string_literal: true

require "rails_helper"

RSpec.describe MatchingChannel, type: :channel do
  let(:user) { create(:user, :onboarded) }

  before { stub_connection current_user: user }

  describe "subscription" do
    it "confirms streaming from the anon-specific matching bucket" do
      subscribe

      expect(subscription).to be_confirmed
      expect(subscription).to have_stream_from("matching:#{user.anon_id}")
    end

    context "when an open conversation already exists for this user" do
      let(:peer) { create(:user, :onboarded) }
      let!(:conversation) do
        a_id, b_id = [ user.anon_id, peer.anon_id ].minmax
        create(:conversation, peer_a_anon_id: a_id, peer_b_anon_id: b_id, ended_at: nil)
      end

      it "replays the `paired` event on subscribe (resolves race when TryPair broadcast before subscription)" do
        subscribe

        expect(subscription).to be_confirmed
        expect(transmissions.last).to eq(
          "event" => "paired",
          "conversation_id" => conversation.id
        )
      end
    end

    context "when the only conversation is already ended" do
      let(:peer) { create(:user, :onboarded) }

      before do
        a_id, b_id = [ user.anon_id, peer.anon_id ].minmax
        create(
          :conversation,
          peer_a_anon_id: a_id,
          peer_b_anon_id: b_id,
          ended_at: 1.minute.ago,
          end_reason: "ended"
        )
      end

      it "does not transmit a stale `paired` event" do
        subscribe

        expect(transmissions).to be_empty
      end
    end
  end
end
