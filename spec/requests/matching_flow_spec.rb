# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Matching flow", type: :request do
  let(:user) { create(:user, :onboarded, mood: "quiet") }

  before { sign_in_anon!(user) }

  describe "POST /matching" do
    it "enqueues via Matching::Enqueue, schedules TryPairJob, and redirects back" do
      expect do
        post matching_path
      end.to have_enqueued_job(Matching::TryPairJob).with("quiet", "ru")

      expect(response).to redirect_to(matching_path)

      redis = Rails.application.config.redis

      score = redis.zscore("match:quiet:ru", user.anon_id)
      expect(score).to be_present
      expect(score.to_f).to be_within(2.0).of(Time.zone.now.to_f)
    end
  end

  describe "GET /matching when already paired" do
    let(:peer) { create(:user, :onboarded, mood: "quiet") }

    it "redirects to the open conversation (resolves second-peer `paired` race)" do
      a_id, b_id = [ user.anon_id, peer.anon_id ].minmax
      conversation = create(
        :conversation,
        peer_a_anon_id: a_id,
        peer_b_anon_id: b_id,
        mood: "quiet",
        ended_at: nil
      )

      get matching_path

      expect(response).to redirect_to(conversation_path(conversation))
    end

    it "still renders /matching when the only conversation is already ended" do
      a_id, b_id = [ user.anon_id, peer.anon_id ].minmax
      create(
        :conversation,
        peer_a_anon_id: a_id,
        peer_b_anon_id: b_id,
        mood: "quiet",
        ended_at: 1.minute.ago,
        end_reason: "ended"
      )

      get matching_path

      # GET /matching теперь auto-enqueue (см. fix/ux-quick-fixes):
      # отдельной CTA-кнопки «Найти собеседника» больше нет, страница
      # сразу показывает индикатор поиска.
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("matching.searching"))
    end

    it "auto-enqueues the user on GET /matching (no second click required)" do
      expect do
        get matching_path
      end.to have_enqueued_job(Matching::TryPairJob).with("quiet", "ru")

      expect(response).to have_http_status(:ok)
      redis = Rails.application.config.redis
      expect(redis.zscore("match:quiet:ru", user.anon_id)).to be_present
    end
  end
end
