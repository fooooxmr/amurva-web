# frozen_string_literal: true

require "rails_helper"

# Covers E10 — Profile editor. Onboarded user can change mood, tags
# and bio without going through onboarding again.
RSpec.describe "Profile editor", type: :system, js: true do
  it "lets an onboarded user change mood, tags and bio" do
    enable_qa_mode!
    pass_onboarding!(mood: "talk", tags: %w[books])

    visit edit_profile_path
    expect(page).to have_content(I18n.t("profile.edit.title"))

    find("label.mood-card", text: I18n.t("onboarding.mood.moods.quiet")).click
    find("label.tag-option", text: I18n.t("onboarding.tags.options.games")).click
    fill_in "profile_bio", with: "I read books on rainy nights."

    click_button I18n.t("profile.edit.submit")

    expect(page).to have_content(I18n.t("profile.flash.updated"))
    me = User.where.not(anon_id: nil).order(:created_at).last
    expect(me.mood).to eq("quiet")
    expect(me.interest_tags).to include("games")
    expect(me.bio).to eq("I read books on rainy nights.")
  end
end
