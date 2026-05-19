# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Legal pages", type: :request do
  describe "Onboarding age-gate links to legal docs" do
    it "renders клиабельные ToS / Privacy / Guidelines в чекбоксе" do
      get "/onboarding/age"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('href="/legal/terms-of-service"')
      expect(response.body).to include('href="/legal/community-guidelines"')
      expect(response.body).to include('href="/legal/privacy-policy"')
      # target=_blank — открытие не убивает прогресс онбординга.
      expect(response.body).to include('target="_blank"')
    end
  end

  describe "Feedback form links to Privacy" do
    it "renders Privacy Policy link в футере формы" do
      get "/feedbacks/new"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('href="/legal/privacy-policy"')
    end
  end

  describe "GET /legal/:slug/history" do
    it "renders version history for privacy-policy (ru)" do
      get "/legal/privacy-policy/history"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("История версий")
      expect(response.body).to include("v1.0")
    end

    it "renders version history for terms-of-service (en)" do
      get "/en/legal/terms-of-service/history"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Version history")
    end

    it "returns 404 for unknown slug" do
      get "/legal/no-such-thing/history"
      expect(response).to have_http_status(:not_found)
    end

    it "links to GitHub when LEGAL_HISTORY_REPO_URL is set" do
      orig = ENV["LEGAL_HISTORY_REPO_URL"]
      ENV["LEGAL_HISTORY_REPO_URL"] = "https://github.com/example/legal"
      get "/legal/privacy-policy/history"
      expect(response.body).to include("https://github.com/example/legal/commits/main")
    ensure
      ENV["LEGAL_HISTORY_REPO_URL"] = orig
    end
  end

  describe "GET /legal" do
    it "returns 200 in default locale" do
      get "/legal"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Юридические документы")
    end

    it "returns 200 in en locale" do
      get "/en/legal"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Legal documents")
    end
  end

  describe "GET /legal/:slug" do
    LegalController::DOCUMENTS.each_key do |slug|
      it "renders #{slug} in ru" do
        get "/legal/#{slug}"
        expect(response).to have_http_status(:ok)
      end

      next if LegalController::DOCUMENTS[slug][:single_lang]

      it "renders #{slug} in en" do
        get "/en/legal/#{slug}"
        expect(response).to have_http_status(:ok)
      end
    end

    it "404s for unknown slug" do
      get "/legal/does-not-exist"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "Backward-compat redirects" do
    it "/privacy → /legal/privacy-policy" do
      get "/privacy"
      expect(response).to redirect_to("/legal/privacy-policy")
      expect(response).to have_http_status(:moved_permanently)
    end

    it "/terms → /legal/terms-of-service" do
      get "/terms"
      expect(response).to redirect_to("/legal/terms-of-service")
    end

    it "/community-guidelines → /legal/community-guidelines" do
      get "/community-guidelines"
      expect(response).to redirect_to("/legal/community-guidelines")
    end

    it "/about → /legal/imprint" do
      get "/about"
      expect(response).to redirect_to("/legal/imprint")
    end
  end
end
