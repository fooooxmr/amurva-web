# frozen_string_literal: true

require "rails_helper"

RSpec.describe "PWA endpoints (E13)", type: :request do
  describe "GET /manifest.json" do
    it "отдаёт корректный webmanifest" do
      get "/manifest.json"
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/json")
      body = JSON.parse(response.body)
      expect(body["name"]).to be_present
      expect(body["start_url"]).to eq("/")
      expect(body["display"]).to eq("standalone")
      expect(body["icons"]).to be_an(Array)
      expect(body["icons"]).not_to be_empty
    end
  end

  describe "GET /service-worker.js" do
    it "отдаёт JS со scope='/' и offline-fallback'ом" do
      get "/service-worker.js"
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to match(%r{application/javascript|text/javascript})
      expect(response.body).to include("addEventListener")
      expect(response.body).to include("offline.html")
    end
  end

  describe "GET /offline.html" do
    it "отдаётся напрямую из public/, без layout'а" do
      get "/offline.html"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("offline__title")
    end
  end
end
