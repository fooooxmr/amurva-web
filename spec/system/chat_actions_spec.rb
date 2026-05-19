# frozen_string_literal: true

require "rails_helper"

# Covers R07 (end), R08 (report), R09 (block). Server-side state changes are
# asserted; the WebSocket auto-reload of the second peer is tracked separately
# in https://github.com/fooooxmr/amurva-web/issues/8.
RSpec.describe "Chat actions", type: :system, js: true do
  before do
    enable_qa_mode!
    pass_onboarding!(mood: "talk")
    visit matching_path
    click_button "[QA] Подсоединить фейкового собеседника"
    expect(page).to have_current_path(%r{/conversations/[0-9A-Z]+}, ignore_query: true)
    auto_accept_confirms!
    @conversation = Conversation.last
  end

  it "ends the conversation when user confirms 'Завершить и найти нового' (R07)" do
    open_chat_action!(I18n.t("conversations.end")) do |modal|
      within(modal) { click_button I18n.t("conversations.end_confirm.confirm") }
    end

    expect(page).to have_current_path(root_path, ignore_query: true)
    @conversation.reload
    expect(@conversation.ended_at).to be_present
    expect(@conversation.end_reason).to eq("ended")
  end

  it "creates a Report and ends the conversation when user reports (R08)" do
    open_chat_action!(I18n.t("conversations.report")) do |modal|
      within(modal) do
        find("label.report-reason", text: I18n.t("reports.reasons.spam")).click
        click_button I18n.t("conversations.report")
      end
    end

    expect(page).to have_current_path(root_path, ignore_query: true)
    @conversation.reload
    expect(@conversation.ended_at).to be_present
    expect(Report.count).to eq(1)
    expect(Report.last.reason).to eq("spam")
  end

  it "«Дальше»: завершает чат и сразу запускает новый поиск" do
    click_link_or_button I18n.t("conversations.end_and_next")

    expect(page).to have_current_path(matching_path, ignore_query: true)
    @conversation.reload
    expect(@conversation.ended_at).to be_present
  end

  it "blocks the peer (Redis block:user key) and ends the chat (R09)" do
    open_chat_action!(I18n.t("conversations.block")) do |modal|
      within(modal) { click_button I18n.t("conversations.block_dialog.confirm") }
    end

    expect(page).to have_current_path(root_path, ignore_query: true)
    @conversation.reload
    expect(@conversation.ended_at).to be_present

    real_user = User.where("anon_id NOT LIKE 'QA%'").first
    peer_id = (@conversation.peer_a_anon_id == real_user.anon_id ? @conversation.peer_b_anon_id : @conversation.peer_a_anon_id)
    redis = Rails.application.config.redis
    blocked_set = redis.smembers("block:user:#{real_user.anon_id}")
    expect(blocked_set).to include(peer_id)
  end
end
