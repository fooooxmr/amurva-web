# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin reports", type: :request do
  let(:admin) { create(:admin_user) }
  let(:alice) { create(:user, :onboarded) }
  let(:bob) { create(:user, :onboarded, abuse_score: 50) }
  let(:conversation) do
    a, b = [ alice.anon_id, bob.anon_id ].minmax
    create(:conversation, peer_a_anon_id: a, peer_b_anon_id: b)
  end
  let!(:report) do
    create(
      :report,
      conversation: conversation,
      reporter_anon_id: alice.anon_id,
      target_anon_id: bob.anon_id,
      reason: "harassment",
      status: "pending"
    )
  end

  before { sign_in admin }

  it "lists pending reports" do
    get admin_reports_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("harassment").or include("Оскорбления")
  end

  it "applies ban from report show" do
    patch admin_report_path(report), params: { moderation_action: "ban" }

    expect(response).to redirect_to(admin_report_path(report))
    expect(report.reload.status).to eq("action_taken")
    expect(bob.reload.banned?).to be(true)
    expect(ModerationAction.where(target_anon_id: bob.anon_id, action: "ban")).to exist
  end
end
