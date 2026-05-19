# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Profiles", type: :request do
  let(:user) { create(:user, :onboarded, mood: "talk", interest_tags: %w[books]) }

  before { sign_in_anon!(user) }

  describe "GET /profile/edit" do
    it "renders the editor for onboarded users" do
      get "/profile/edit"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("profile.edit.title"))
      expect(response.body).to include(I18n.t("profile.edit.mood_legend"))
    end

    it "redirects to onboarding when mood is missing" do
      user.update!(mood: nil)

      get "/profile/edit"

      expect(response).to redirect_to(age_onboarding_path)
    end
  end

  describe "PATCH /profile" do
    it "updates mood/tags/bio and flashes success" do
      patch "/profile",
            params: { mood: "quiet", interest_tags: %w[games music], bio: "hello there" }

      expect(response).to redirect_to(edit_profile_path)
      follow_redirect!
      expect(response.body).to include(I18n.t("profile.flash.updated"))

      user.reload
      expect(user.mood).to eq("quiet")
      expect(user.interest_tags).to eq(%w[games music])
      expect(user.bio).to eq("hello there")
    end

    it "re-renders the editor on validation failure" do
      patch "/profile", params: { mood: "ecstatic" }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(user.reload.mood).to eq("talk")
    end
  end
end
