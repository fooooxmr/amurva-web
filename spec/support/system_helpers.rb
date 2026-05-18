# frozen_string_literal: true

# Reusable Capybara helpers for system specs. Drives flows via real UI clicks
# whenever possible; only falls back to QA test-kit endpoints when the goal is
# to verify a downstream behaviour, not the upstream flow itself.
module SystemHelpers
  def enable_qa_mode!
    visit root_path
    click_button "Включить QA mode" if page.has_button?("Включить QA mode", wait: 2)
  end

  def pass_onboarding!(mood: "talk", tags: [])
    visit age_onboarding_path
    check "Мне есть 18 лет, я понимаю правила pet-проекта Amurva."
    click_button "Далее"

    find("label.mood-option", text: I18n.t("onboarding.mood.moods.#{mood}")).click
    click_button "Далее"

    expect(page).to have_current_path(tags_onboarding_path, ignore_query: true)
    tags.each do |t|
      find("label.tag-option", text: I18n.t("onboarding.tags.options.#{t}")).click
    end
    click_button "Завершить"
  end

  # Loads ULID from the conversation URL after pairing.
  def current_conversation_id
    match = current_path.match(%r{/conversations/([0-9A-Z]+)})
    match && match[1]
  end

  def qa_fake_peer_message(kind: "random")
    click_button case kind
    when "link" then "[QA] Peer пишет ссылку (модерация)"
    else "[QA] Peer пишет случайное"
    end
  end

  def qa_fake_peer_end
    click_button "[QA] Peer завершает разговор"
  end

  # Auto-accept any native confirm() dialog (used by Turbo data-turbo-confirm).
  # Capybara's `accept_confirm` block flakes here because Turbo accelerates the
  # form submission before the dialog handler is registered.
  def auto_accept_confirms!
    page.execute_script("window.confirm = function () { return true; }")
  end
end

RSpec.configure do |config|
  config.include SystemHelpers, type: :system
end
