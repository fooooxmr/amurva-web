# frozen_string_literal: true

require "rails_helper"

# Covers R06 (chat round-trip: send → server stores → peer receives) and R10
# (URL message blocked by moderation). Both use the QA test kit's
# fake_peer_message endpoint so we don't need a second Capybara session.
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

  it "drops messages that contain URLs at the moderation layer (R10)" do
    click_button "[QA] Peer пишет ссылку (модерация)"

    expect(page).to have_current_path(%r{/conversations/[0-9A-Z]+}, ignore_query: true)
    within(".chat-messages") do
      expect(page).to have_no_selector("li.chat-message", text: /https?:/)
    end
  end
end
