# frozen_string_literal: true

require "rails_helper"

# Smoke spec validating Capybara + Cuprite + QA test kit wiring. Real
# regression flows live in `spec/system/*_spec.rb` once this passes.
RSpec.describe "QA test kit", type: :system, js: true do
  it "exposes the QA toolbar after enabling QA mode" do
    visit "/"

    expect(page).to have_button("Включить QA mode")
    click_button "Включить QA mode"

    expect(page).to have_button("Выключить QA")
    expect(page).to have_button("Login as admin")
  end
end
