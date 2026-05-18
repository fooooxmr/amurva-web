# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Matching flow", type: :request do
  let(:user) { create(:user, :onboarded, mood: "quiet") }

  before { sign_in_anon!(user) }

  describe "POST /matching" do
    it "enqueues via Matching::Enqueue, schedules TryPairJob, and redirects back" do
      expect do
        post matching_path
      end.to have_enqueued_job(Matching::TryPairJob).with("quiet")

      expect(response).to redirect_to(matching_path)

      redis = Rails.application.config.redis

      score = redis.zscore("match:quiet:ru", user.anon_id)
      expect(score).to be_present
      expect(score.to_f).to be_within(2.0).of(Time.zone.now.to_f)
    end
  end
end
