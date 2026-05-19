# frozen_string_literal: true

# Reusable Capybara helpers for system specs. Drives flows via real UI clicks
# whenever possible; only falls back to QA test-kit endpoints when the goal is
# to verify a downstream behaviour, not the upstream flow itself.
module SystemHelpers
  def enable_qa_mode!
    visit root_path
    click_button "Включить QA mode" if page.has_button?("Включить QA mode", wait: 2)
  end

  def pass_onboarding!(mood: "talk", tags: [], bio: nil)
    visit age_onboarding_path
    confirm_age_via_choice_card!
    click_button I18n.t("onboarding.age.submit")

    find("label.mood-card", text: I18n.t("onboarding.mood.moods.#{mood}")).click
    click_button I18n.t("onboarding.mood.submit")

    expect(page).to have_current_path(tags_onboarding_path, ignore_query: true)
    tags.each do |t|
      find("label.tag-option", text: I18n.t("onboarding.tags.options.#{t}")).click
    end
    fill_in "bio", with: bio if bio.present?
    click_button I18n.t("onboarding.tags.submit")
  end

  # The age confirmation control is a card-as-button — the native checkbox is
  # visually hidden and Capybara cannot drive it directly. Click the parent
  # <label> instead so `:has-checked` styling and the form submission both fire.
  def confirm_age_via_choice_card!
    label = find("label.choice-card", text: I18n.t("onboarding.age.checkbox_label"))
    label.click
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

  # Legacy: the chat safety menu used to be a <details> spoiler.
  # After the v2 redesign, end / report / block are visible toolbar buttons
  # that open dedicated modal dialogs. Keep this no-op so older specs that
  # still call it don't blow up; new specs interact with the toolbar
  # directly via {open_chat_action!}.
  def open_chat_safety_menu!
    nil
  end

  # Opens one of the toolbar modals (report / block / end) and yields the
  # modal scope so the test can drive its form.
  def open_chat_action!(action_label)
    button = first(".chat-toolbar__btn", text: action_label, visible: :all)
    raise Capybara::ElementNotFound, "Toolbar button #{action_label.inspect} not found" unless button

    slot = button.find(:xpath, "./ancestor::*[contains(@class,'chat-toolbar__slot')]")
    button.click
    modal = slot.find(".modal", visible: :visible)
    yield modal if block_given?
    modal
  end
end

RSpec.configure do |config|
  config.include SystemHelpers, type: :system
end
