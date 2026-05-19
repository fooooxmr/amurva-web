# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Legal pages", type: :request do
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
