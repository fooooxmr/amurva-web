# frozen_string_literal: true

require "rails_helper"

RSpec.describe "UK geoblock", type: :request do
  context "with CF-IPCountry: GB" do
    it "redirects root to /blocked/uk" do
      get "/", headers: { "CF-IPCountry" => "GB" }
      expect(response).to redirect_to("/blocked/uk")
    end

    it "lets /legal through" do
      get "/legal", headers: { "CF-IPCountry" => "GB" }
      expect(response).to have_http_status(:ok)
    end

    it "lets /blocked/uk render with HTTP 451" do
      get "/blocked/uk", headers: { "CF-IPCountry" => "GB" }
      expect(response).to have_http_status(:unavailable_for_legal_reasons)
      expect(response.body).to include("not available in the UK")
    end

    it "lets /dsr-request through (so UK users can exercise rights)" do
      get "/dsr-request", headers: { "CF-IPCountry" => "GB" }
      expect(response).to have_http_status(:ok)
    end
  end

  context "with CF-IPCountry: DE" do
    it "renders / normally" do
      get "/", headers: { "CF-IPCountry" => "DE" }
      expect(response).to have_http_status(:ok)
    end
  end

  context "without CF-IPCountry header" do
    it "does not block" do
      get "/legal"
      expect(response).to have_http_status(:ok)
    end
  end
end
