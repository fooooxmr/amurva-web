# frozen_string_literal: true

require "rails_helper"

# Covers R01 (age), R02 (mood), R03 (tags+complete) and R01-N (negative).
RSpec.describe "Onboarding flow", type: :system, js: true do
  it "walks through age → mood → tags → home (R01-R03)" do
    visit age_onboarding_path

    expect(page).to have_content(I18n.t("onboarding.age.title"))
    confirm_age_via_choice_card!
    click_button I18n.t("onboarding.age.submit")

    expect(page).to have_current_path(mood_onboarding_path, ignore_query: true)
    find("label.mood-card", text: I18n.t("onboarding.mood.moods.talk")).click
    click_button I18n.t("onboarding.mood.submit")

    expect(page).to have_current_path(tags_onboarding_path, ignore_query: true)
    find("label.tag-option", text: I18n.t("onboarding.tags.options.music")).click
    click_button I18n.t("onboarding.tags.submit")

    expect(page).to have_current_path(root_path, ignore_query: true)
    expect(page).to have_link(I18n.t("matching.cta_resume"), href: matching_path)
  end

  it "сохраняет выбранные языки общения при выборе настроения" do
    visit age_onboarding_path
    confirm_age_via_choice_card!
    click_button I18n.t("onboarding.age.submit")

    expect(page).to have_current_path(mood_onboarding_path, ignore_query: true)
    find("label.mood-card", text: I18n.t("onboarding.mood.moods.talk")).click

    # ru уже включен (дефолт). Доcбираем en.
    find("label.tag-option", text: I18n.t("languages.en")).click
    click_button I18n.t("onboarding.mood.submit")

    expect(page).to have_current_path(tags_onboarding_path, ignore_query: true)

    me = User.where.not(anon_id: nil).order(:created_at).last
    expect(me.preferred_languages).to match_array(%w[ru en])
  end

  it "blocks age confirmation when checkbox is unchecked (R01-N)" do
    visit age_onboarding_path

    click_button I18n.t("onboarding.age.submit")

    expect(page).to have_current_path(age_onboarding_path, ignore_query: true)
    # The native checkbox is visually hidden behind the choice-card label;
    # assert against the underlying input directly without visibility filter.
    expect(page).to have_field(
      I18n.t("onboarding.age.checkbox_label"),
      checked: false,
      visible: :all
    )
  end
end
