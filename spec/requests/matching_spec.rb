# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Matching guards", type: :request do
  describe "banned user" do
    let(:banned_user) do
      create(:user, :onboarded, mood: "quiet", banned_until: 1.day.from_now)
    end

    before { sign_in_anon!(banned_user) }

    it "redirects GET /matching to root with banned alert" do
      get matching_path

      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to eq(I18n.t("matching.errors.banned"))
    end

    it "redirects POST /matching to root with banned alert and does not enqueue" do
      expect do
        post matching_path
      end.not_to have_enqueued_job(Matching::TryPairJob)

      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to eq(I18n.t("matching.errors.banned"))
    end
  end

  describe "parallel matching for users with persistent conversations" do
    let(:me)   { create(:user, :onboarded, mood: "talk") }
    let(:peer) { create(:user, :onboarded, mood: "talk") }

    before { sign_in_anon!(me) }

    it "still allows GET /matching when only a mutual-favorite (persistent) chat is open" do
      a, b = [ me.anon_id, peer.anon_id ].minmax
      create(:conversation, peer_a_anon_id: a, peer_b_anon_id: b, persistent: true)

      get matching_path

      expect(response).to have_http_status(:ok)
    end

    it "redirects to the ephemeral conversation instead of /matching" do
      a, b = [ me.anon_id, peer.anon_id ].minmax
      conv = create(:conversation, peer_a_anon_id: a, peer_b_anon_id: b, persistent: false)

      get matching_path

      expect(response).to redirect_to(conversation_path(conv))
    end

    it "blocks POST /matching once the parallel limit is reached" do
      MatchingController::MAX_PARALLEL_CONVERSATIONS.times do |i|
        partner = create(:user, :onboarded, mood: "talk")
        a, b = [ me.anon_id, partner.anon_id ].minmax
        create(:conversation, peer_a_anon_id: a, peer_b_anon_id: b, persistent: true,
                              created_at: i.minutes.ago)
      end

      expect { post matching_path }.not_to have_enqueued_job(Matching::TryPairJob)
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to include(MatchingController::MAX_PARALLEL_CONVERSATIONS.to_s)
    end
  end
end
