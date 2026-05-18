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
end
