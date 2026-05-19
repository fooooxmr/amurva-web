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
    it "creates a Feedback and redirects to public ticket page" do
      expect {
        post feedbacks_path, params: { feedback: { kind: "wish", body: "Add reactions please" } }
      }.to change(Feedback, :count).by(1)

      fb = Feedback.last
      expect(fb.public_token).to be_present
      expect(fb.status).to eq("open")
      expect(response).to redirect_to(public_feedback_path(fb.public_token))
      follow_redirect!
      expect(response.body).to include(I18n.t("feedbacks.show.title"))
    end

    it "accepts the quote_suggestion kind" do
      post feedbacks_path,
           params: { feedback: { kind: "quote_suggestion", body: "talk: тишина перед грозой — это уже разговор" } }

      expect(response).to have_http_status(:redirect)
      expect(Feedback.last.kind).to eq("quote_suggestion")
    end

    it "stores author_anon_id when cookie is present" do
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

  describe "GET /feedbacks/:token (public)" do
    let!(:fb) { Feedback.create!(kind: "wish", body: "Long enough body here") }

    it "renders by public_token" do
      get public_feedback_path(fb.public_token)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(fb.body)
      expect(response.body).to include(I18n.t("feedbacks.show.no_reply_yet"))
    end

    it "shows admin reply when present" do
      fb.update!(admin_reply: "Спасибо, разбираемся.", admin_replied_at: Time.current, status: "in_progress")
      get public_feedback_path(fb.public_token)
      expect(response.body).to include("Спасибо, разбираемся.")
      expect(response.body).to include(I18n.t("feedbacks.statuses.in_progress"))
    end

    it "returns 404 for unknown token" do
      get public_feedback_path("not-a-real-token")
      expect(response).to have_http_status(:not_found)
    end
  end
end
