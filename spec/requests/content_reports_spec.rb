# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Content reports", type: :request do
  describe "GET /report" do
    it "renders the form" do
      get "/report"
      expect(response).to have_http_status(:ok)
      expect(response.body).to match(/Сообщить о нарушении/i)
    end
  end

  describe "POST /report" do
    let(:valid_params) do
      {
        content_report: {
          category: "harassment",
          description: "Some user was harassing me with repeated insults in the chat.",
          good_faith: "1",
          target_locator: "01HQK7N4R6E8X1Y2Z3W4V5U6T7",
          contact_email: "reporter@example.com"
        }
      }
    end

    it "creates and redirects to show" do
      expect {
        post "/report", params: valid_params
      }.to change(ContentReport, :count).by(1)

      report = ContentReport.last
      expect(response).to redirect_to(content_report_path(report))
      expect(report.public_id).to start_with("REP-")
      expect(report.status).to eq("received")
    end

    it "rejects submission without good_faith" do
      params = valid_params.deep_dup
      params[:content_report][:good_faith] = "0"

      expect {
        post "/report", params: params
      }.not_to change(ContentReport, :count)
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "rejects submission with too-short description" do
      params = valid_params.deep_dup
      params[:content_report][:description] = "tiny"

      expect {
        post "/report", params: params
      }.not_to change(ContentReport, :count)
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
