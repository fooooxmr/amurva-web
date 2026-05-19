# frozen_string_literal: true

require "rails_helper"

# Lazy-pool endpoint для mood-quote stimulus-controller. Должен:
#   * возвращать JSON {mood, pool: [...]} для каждого валидного mood;
#   * быть кэшируемым (public, Cache-Control max-age=3600);
#   * 404'ить для невалидных mood'ов (защита от перебора i18n-ключей).
RSpec.describe "Quotes", type: :request do
  %w[talk argue quiet sad flirt].each do |mood|
    it "returns the pool for mood=#{mood}" do
      get "/quotes/#{mood}", as: :json

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/json")
      body = JSON.parse(response.body)
      expect(body["mood"]).to eq(mood)
      expect(body["pool"]).to be_an(Array)
      expect(body["pool"].size).to be >= 50
      expect(body["pool"]).to all(be_a(String))
    end
  end

  it "returns 404 for unknown moods (blocks i18n key enumeration)" do
    get "/quotes/unknown_mood", as: :json
    expect(response).to have_http_status(:not_found)
  end

  it "sets public cache headers for CDN-ability" do
    get "/quotes/talk", as: :json
    cache_control = response.headers["Cache-Control"]
    expect(cache_control).to include("public")
    expect(cache_control).to include("max-age=3600")
  end
end
