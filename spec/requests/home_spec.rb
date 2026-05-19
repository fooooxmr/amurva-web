# frozen_string_literal: true

require "rails_helper"

# Covers E16a — Resume active conversation from the landing page.
# When a fully-onboarded user has an open `Conversation`, the home page must
# show the "Resume conversation" CTA pointing at /conversations/:id. When the
# conversation is ended, the CTA falls back to /matching.
RSpec.describe "Home", type: :request do
  let(:current_user) { create(:user, :onboarded, mood: "talk") }
  let(:peer) { create(:user, :onboarded, mood: "talk") }

  before { sign_in_anon!(current_user) }

  context "with an active conversation" do
    let!(:conversation) do
      create(:conversation,
             peer_a_anon_id: current_user.anon_id,
             peer_b_anon_id: peer.anon_id,
             mood: "talk")
    end

    it "renders the resume CTA pointing at the conversation" do
      get "/"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("home.resume_chat.cta"))
      expect(response.body).to include("/conversations/#{conversation.id}")
    end

    it "falls back to /matching once the conversation has ended" do
      conversation.update!(ended_at: Time.current, end_reason: "ended")

      get "/"

      expect(response.body).not_to include(I18n.t("home.resume_chat.cta"))
      expect(response.body).to include(I18n.t("matching.cta_resume"))
    end
  end

  context "without an active conversation" do
    it "renders the standard matching CTA" do
      get "/"

      expect(response.body).not_to include(I18n.t("home.resume_chat.cta"))
      expect(response.body).to include(I18n.t("matching.cta_resume"))
    end
  end

  context "without onboarding" do
    let(:current_user) { create(:user) }

    it "renders the onboarding CTA and skips the resume block" do
      get "/"

      expect(response.body).not_to include(I18n.t("home.resume_chat.cta"))
      expect(response.body).to include(I18n.t("home.index.cta"))
    end
  end
end
