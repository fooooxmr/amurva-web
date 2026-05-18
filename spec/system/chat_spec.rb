# frozen_string_literal: true

require "rails_helper"

# Covers R06 (chat round-trip: send → server stores → peer receives) and R10
# (sentinel-flagged "link" message blocked by moderation). Both use the QA
# test kit's fake_peer_message endpoint so we don't need a second Capybara
# session. After PR #19 bare URLs no longer block; the QA "ссылка" payload
# pairs every URL with a sentinel scam trigger so this regression still
# asserts the stop-words → :blocked path end-to-end.
RSpec.describe "Chat", type: :system, js: true do
  before do
    enable_qa_mode!
    pass_onboarding!(mood: "talk")
    visit matching_path
    click_button "[QA] Подсоединить фейкового собеседника"
    expect(page).to have_current_path(%r{/conversations/[0-9A-Z]+}, ignore_query: true)
  end

  it "shows a message from the peer via ActionCable (R06)" do
    expect(page).to have_selector(".chat-messages")

    click_button "[QA] Peer пишет случайное"

    within(".chat-messages") do
      expect(page).to have_selector("li.chat-message", wait: 5, minimum: 1)
    end
  end

  it "drops sentinel-flagged messages at the moderation layer (R10)" do
    click_button "[QA] Peer пишет ссылку (модерация)"

    expect(page).to have_current_path(%r{/conversations/[0-9A-Z]+}, ignore_query: true)
    within(".chat-messages") do
      expect(page).to have_no_selector("li.chat-message", text: /https?:/)
      expect(page).to have_no_selector("li.chat-message", text: /pet_scam_block_trigger/)
    end
  end
end
