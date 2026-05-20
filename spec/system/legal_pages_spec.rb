# frozen_string_literal: true

require "rails_helper"

# Covers R04: legal/info pages render with the canonical footer cross-links.
# The footer was restructured under Legal Foundation v1.0 (ADR-0015); the
# old `/about` page is now `/legal/imprint` ("Об операторе") and we expose
# more cross-links (cookie / age / takedown / transparency / DSR).
RSpec.describe "Legal & info pages", type: :system do
  # path → content-marker (a label that must appear on the rendered page).
  PAGES = {
    "/privacy"               => "Политика конфиденциальности",
    "/terms"                 => "Условия использования",
    "/community-guidelines"  => "Правила сообщества",
    "/legal/imprint"         => "Об операторе"
  }.freeze

  FOOTER_LINKS = [
    "Конфиденциальность",
    "Условия",
    "Правила сообщества",
    "Cookie",
    "18+",
    "Жалобы",
    "Об операторе"
  ].freeze

  PAGES.each do |path, marker|
    it "renders #{path} with canonical footer cross-links" do
      visit path
      expect(page).to have_content(marker)

      FOOTER_LINKS.each do |label|
        expect(page).to have_link(label)
      end
    end
  end
end
