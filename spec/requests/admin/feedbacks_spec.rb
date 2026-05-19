# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin feedbacks", type: :request do
  let(:admin) { create(:admin_user) }
  let!(:open_fb)   { Feedback.create!(kind: "wish", body: "Add reactions to messages") }
  let!(:closed_fb) { Feedback.create!(kind: "bug", body: "Old bug body text", resolved_at: 1.day.ago) }

  before { sign_in admin }

  describe "GET /admin/feedbacks" do
    it "shows pending feedbacks by default" do
      get admin_feedbacks_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Add reactions")
      expect(response.body).not_to include("Old bug body")
    end

    it "shows resolved feedbacks when filter=resolved" do
      get admin_feedbacks_path(filter: "resolved")
      expect(response.body).to include("Old bug body")
      expect(response.body).not_to include("Add reactions")
    end

    it "filters by kind" do
      get admin_feedbacks_path(filter: "resolved", kind: "bug")
      expect(response.body).to include("Old bug body")
    end
  end

  describe "GET /admin/feedbacks/:id" do
    it "renders details" do
      get admin_feedback_path(open_fb)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(open_fb.body)
    end
  end

  describe "PATCH /admin/feedbacks/:id" do
    it "resolves with action_kind=resolve" do
      patch admin_feedback_path(open_fb, action_kind: "resolve"), params: { admin_note: "Already done" }
      expect(response).to redirect_to(admin_feedbacks_path)
      expect(open_fb.reload).not_to be_pending
      expect(open_fb.admin_note).to eq("Already done")
    end

    it "reopens with action_kind=reopen" do
      patch admin_feedback_path(closed_fb, action_kind: "reopen")
      expect(response).to redirect_to(admin_feedback_path(closed_fb))
      expect(closed_fb.reload).to be_pending
    end
  end
end
