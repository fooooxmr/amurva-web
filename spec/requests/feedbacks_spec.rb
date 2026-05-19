# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Feedbacks", type: :request do
  describe "GET /feedbacks/new" do
    it "renders the form (no auth required)" do
      get new_feedback_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("feedbacks.new.title"))
    end
  end

  describe "POST /feedbacks" do
    it "creates a Feedback and redirects to new form with flash" do
      expect {
        post feedbacks_path, params: { feedback: { kind: "wish", body: "Add reactions please" } }
      }.to change(Feedback, :count).by(1)

      expect(response).to redirect_to(new_feedback_path)
      follow_redirect!
      expect(response.body).to include(I18n.t("feedbacks.flash.success"))
    end

    it "stores author_anon_id when cookie is present" do
      # forcing cookie via test request — ApplicationController sets it on first hit
      get root_path
      post feedbacks_path, params: { feedback: { kind: "bug", body: "Something broke here" } }

      expect(Feedback.last.author_anon_id).to be_present
    end

    it "re-renders form with errors for short body" do
      post feedbacks_path, params: { feedback: { kind: "wish", body: "no" } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Body")
    end

    it "rejects unknown kind" do
      post feedbacks_path, params: { feedback: { kind: "spam", body: "Valid body text" } }
      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
