# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Sitemap", type: :request do
  it "renders sitemap.xml" do
    get "/sitemap.xml"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("<urlset")
    expect(response.body).to include("https://maskchat.app/")
    expect(response.body).to include("https://maskchat.app/legal/privacy-policy")
    expect(response.body).to include("https://maskchat.app/en/legal/privacy-policy")
  end
end
