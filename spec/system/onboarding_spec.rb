# frozen_string_literal: true

require "rails_helper"

# Covers R01 (age), R02 (mood), R03 (tags+complete) and R01-N (negative).
RSpec.describe "Onboarding flow", type: :system, js: true do
  it "walks through age → mood → tags → home (R01-R03)" do
    visit age_onboarding_path

    expect(page).to have_content(I18n.t("onboarding.age.title"))
    check "Мне есть 18 лет, я понимаю правила pet-проекта Amurva."
    click_button "Далее"

    expect(page).to have_current_path(mood_onboarding_path, ignore_query: true)
    find("label.mood-option", text: I18n.t("onboarding.mood.moods.talk")).click
    click_button "Далее"

    expect(page).to have_current_path(tags_onboarding_path, ignore_query: true)
    find("label.tag-option", text: I18n.t("onboarding.tags.options.music")).click
    click_button "Завершить"

    expect(page).to have_current_path(root_path, ignore_query: true)
    expect(page).to have_link(I18n.t("matching.title"), href: matching_path)
  end

  it "blocks age confirmation when checkbox is unchecked (R01-N)" do
    visit age_onboarding_path

    click_button "Далее"

    expect(page).to have_current_path(age_onboarding_path, ignore_query: true)
    expect(page).to have_field(
      "Мне есть 18 лет, я понимаю правила pet-проекта Amurva.",
      checked: false
    )
  end
end
