# frozen_string_literal: true

require "rails_helper"

# Covers R11 (admin dashboard with stats), R12 (report queue + ban moderation),
# R13 (user search by anon_id).
RSpec.describe "Admin v0", type: :system, js: true do
  let(:admin) { create(:admin_user) }

  before { sign_in admin }

  it "renders dashboard with DAU / pending / users stats (R11)" do
    reporter = create(:user, :onboarded)
    target = create(:user, :onboarded)
    create(:user, :onboarded)
    create(:report,
           reporter_anon_id: reporter.anon_id,
           target_anon_id: target.anon_id,
           status: :pending)

    visit admin_root_path

    expect(page).to have_content(I18n.t("admin.dashboard.title"))
    expect(page).to have_content(I18n.t("admin.dashboard.dau"))
    expect(page).to have_content(I18n.t("admin.dashboard.pending_reports"))
    expect(page).to have_content(I18n.t("admin.dashboard.total_users"))
  end

  it "applies a ban via the report moderation flow (R12)" do
    reporter = create(:user, :onboarded)
    target = create(:user, :onboarded)
    report = create(:report,
                    reporter_anon_id: reporter.anon_id,
                    target_anon_id: target.anon_id,
                    reason: "spam",
                    status: :pending)

    visit admin_report_path(report)
    click_button I18n.t("admin.moderation.actions.ban")
    expect(page).to have_content(I18n.t("admin.reports.flash.resolved"))

    report.reload
    expect(report.status).to eq("action_taken")
    expect(report.action_taken).to eq("ban")

    target.reload
    expect(target.banned_until).to be_present
    expect(ModerationAction.last.action).to eq("ban")
  end

  it "finds a user by anon_id via the search form (R13)" do
    target = create(:user, :onboarded, nickname: "GentleWave-372")

    visit admin_users_path
    fill_in "q", with: target.anon_id
    click_button I18n.t("admin.users.search")

    expect(page).to have_link(target.anon_id)
    click_link target.anon_id

    expect(page).to have_content(target.nickname)
    expect(page).to have_button(I18n.t("admin.moderation.actions.ban"))
  end
end
