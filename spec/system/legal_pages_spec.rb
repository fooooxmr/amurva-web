# frozen_string_literal: true

require "rails_helper"

# Covers R04: all four legal/info pages render with capitalized cross-links.
RSpec.describe "Legal & info pages", type: :system do
  PAGES = {
    "Конфиденциальность" => "/privacy",
    "Условия" => "/terms",
    "Правила сообщества" => "/community-guidelines",
    "О проекте" => "/about"
  }.freeze

  PAGES.each do |label, path|
    it "renders #{label} (#{path}) with footer cross-links capitalized" do
      visit path
      expect(page).to have_content(label)

      PAGES.each_key do |other_label|
        expect(page).to have_link(other_label)
      end
    end
  end
end
