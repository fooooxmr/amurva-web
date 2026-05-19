# frozen_string_literal: true

require "rails_helper"

# Covers R05 (matching → conversation) and R14 (banned user redirected from /matching).
# Pairing relies on the QA test kit's fake-peer endpoint so we don't need a
# second Capybara session; the matchmaking service itself is covered by
# `spec/services/matching/try_pair_spec.rb`.
RSpec.describe "Matching", type: :system, js: true do
  it "pairs the current user with a synthetic peer and lands on /conversations/:id (R05)" do
    enable_qa_mode!
    pass_onboarding!(mood: "talk")

    visit matching_path
    # /matching теперь авто-enqueue — пользователь сразу видит индикатор поиска
    # (CTA «Найти собеседника» больше не нужен, см. fix/ux-quick-fixes).
    expect(page).to have_content(I18n.t("matching.searching"))

    click_button "[QA] Подсоединить фейкового собеседника"

    expect(page).to have_current_path(%r{/conversations/[0-9A-Z]+}, ignore_query: true)
    expect(page).to have_css(".chat-page")
    expect(page).to have_content(I18n.t("conversations.peer_label"))
    expect(Conversation.count).to eq(1)
    expect(Conversation.first.mood).to eq("talk")
  end

  it "redirects banned users away from /matching with an alert (R14)" do
    enable_qa_mode!
    pass_onboarding!(mood: "talk")

    visit root_path
    click_button "Ban self (60s)"

    visit matching_path
    expect(page).to have_current_path(root_path, ignore_query: true)
    expect(page).to have_content(I18n.t("matching.errors.banned"))
  end
end
