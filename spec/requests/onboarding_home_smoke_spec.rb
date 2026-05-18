# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Onboarding homepage smoke flow", type: :request do
  it "walks anon onboarding and surfaces matching from GET /" do
    host! "www.example.com"

    get root_path
    expect(response).to have_http_status(:ok)

    get age_onboarding_path
    expect(response).to have_http_status(:ok)
    post confirm_age_onboarding_path, params: { age_confirmed: true }
    follow_redirect!

    get mood_onboarding_path
    expect(response).to have_http_status(:ok)
    post select_mood_onboarding_path, params: { mood: "talk" }
    follow_redirect!

    get tags_onboarding_path
    expect(response).to have_http_status(:ok)
    post complete_onboarding_path, params: { interest_tags: [] }
    follow_redirect!

    expect(response.request.path).to eq(root_path)
    expect(response.body).to include(I18n.t("matching.cta_resume"))
  end
end
