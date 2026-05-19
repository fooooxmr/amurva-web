# frozen_string_literal: true

require "rails_helper"

RSpec.describe "DSR requests", type: :request do
  describe "GET /dsr-request" do
    it "renders the form" do
      get "/dsr-request"
      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /dsr-request" do
    let(:valid_params) do
      {
        dsr_request: {
          request_type: "access",
          jurisdiction: "eu",
          description: "Please provide a copy of all data you hold about my anon_id.",
          contact_email: "user@example.com"
        }
      }
    end

    it "creates with a computed deadline" do
      expect {
        post "/dsr-request", params: valid_params
      }.to change(DsrRequest, :count).by(1)

      dsr = DsrRequest.last
      expect(response).to redirect_to(dsr_request_path(dsr))
      expect(dsr.public_id).to start_with("DSR-")
      expect(dsr.deadline_at).to be_within(1.day).of(30.days.from_now)
    end

    it "uses 14-day deadline for RU" do
      params = valid_params.deep_dup
      params[:dsr_request][:jurisdiction] = "ru"
      post "/dsr-request", params: params
      expect(DsrRequest.last.deadline_at).to be_within(1.day).of(14.days.from_now)
    end

    it "uses 45-day deadline for US-CA" do
      params = valid_params.deep_dup
      params[:dsr_request][:jurisdiction] = "us_ca"
      post "/dsr-request", params: params
      expect(DsrRequest.last.deadline_at).to be_within(1.day).of(45.days.from_now)
    end

    it "rejects without contact_email" do
      params = valid_params.deep_dup
      params[:dsr_request][:contact_email] = ""
      expect {
        post "/dsr-request", params: params
      }.not_to change(DsrRequest, :count)
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
