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

  describe "matching with already-promoted (persistent + ended) favorites" do
    let(:me)   { create(:user, :onboarded, mood: "talk") }
    let(:peer) { create(:user, :onboarded, mood: "talk") }

    before { sign_in_anon!(me) }

    it "lets the user search freely when mutual-favorite chats are archived" do
      # promoted chats имеют ended_at + persistent=true → не active
      a, b = [ me.anon_id, peer.anon_id ].minmax
      create(:conversation,
             peer_a_anon_id: a, peer_b_anon_id: b,
             persistent: true,
             ended_at: 1.minute.ago,
             end_reason: "promoted")

      get matching_path

      expect(response).to have_http_status(:ok)
    end

    it "redirects to an active ephemeral conversation instead of /matching" do
      a, b = [ me.anon_id, peer.anon_id ].minmax
      conv = create(:conversation, peer_a_anon_id: a, peer_b_anon_id: b, persistent: false)

      get matching_path

      expect(response).to redirect_to(conversation_path(conv))
    end
  end

  describe "DELETE /matching (cancel search)" do
    let(:me) { create(:user, :onboarded, mood: "talk") }
    let(:redis) { Rails.application.config.redis }

    before do
      sign_in_anon!(me)
      Matching::Enqueue.new(mood: "talk", user_id: me.anon_id).call
    end

    it "removes the user from the queue and redirects home with notice" do
      expect(redis.zscore("match:talk:ru", me.anon_id)).not_to be_nil

      delete matching_path

      expect(redis.zscore("match:talk:ru", me.anon_id)).to be_nil
      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq(I18n.t("matching.cancelled"))
    end

    it "is idempotent (no error if already off queue)" do
      Matching::Dequeue.new(mood: "talk", user_id: me.anon_id).call

      delete matching_path

      expect(response).to redirect_to(root_path)
    end
  end
end
