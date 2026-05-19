# frozen_string_literal: true

require "rails_helper"

# Covers E10 — Profile editor. Onboarded user can change mood, tags
# and bio without going through onboarding again.
# С момента перехода на auto-save «Сохранить» больше нет — поля
# сохраняются по клику/вводу, индикатор показывает статус.
RSpec.describe "Profile editor", type: :system, js: true do
  it "сохраняет mood / tag / bio автоматически без кнопки submit" do
    enable_qa_mode!
    pass_onboarding!(mood: "talk", tags: %w[books])

    visit edit_profile_path
    expect(page).to have_content(I18n.t("profile.edit.title"))

    find("label.mood-card", text: I18n.t("onboarding.mood.moods.quiet")).click
    expect(page).to have_css(
      ".profile-saved-indicator[data-state='saved']",
      text: I18n.t("profile.edit.auto_save.saved"),
      wait: 5
    )

    find("label.tag-option", text: I18n.t("onboarding.tags.options.games")).click
    expect(page).to have_css(".profile-saved-indicator[data-state='saved']", wait: 5)

    fill_in "profile_bio", with: "I read books on rainy nights."
    # debounce 400ms + сервер; даём чуть запаса
    expect(page).to have_css(".profile-saved-indicator[data-state='saved']", wait: 5)

    me = User.where.not(anon_id: nil).order(:created_at).last
    expect(me.mood).to eq("quiet")
    expect(me.interest_tags).to include("games")
    expect(me.bio).to eq("I read books on rainy nights.")
  end

  it "не сбрасывает фон/палитру (UI стабилен, меняется только подложка)" do
    enable_qa_mode!
    pass_onboarding!(mood: "talk", tags: [])
    visit edit_profile_path

    # accent-цвет btn-primary НЕ должен зависеть от mood —
    # фиксированная теплая палитра.
    color_before = page.evaluate_script(
      "getComputedStyle(document.documentElement).getPropertyValue('--accent').trim()"
    )
    find("label.mood-card", text: I18n.t("onboarding.mood.moods.quiet")).click
    expect(page).to have_css("body[data-mood='quiet']")
    color_after = page.evaluate_script(
      "getComputedStyle(document.documentElement).getPropertyValue('--accent').trim()"
    )

    expect(color_after).to eq(color_before)
  end
end
