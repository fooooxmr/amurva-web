# frozen_string_literal: true

require "rails_helper"

# Sanity-check для регрессии «mobile tabbar уехал вверх»:
# на 390×844 (mobile) tabbar должен быть fixed bottom (т.е. лежать
# у нижнего края viewport, а не в шапке).
RSpec.describe "Mobile tabbar position", type: :system, js: true do
  before do
    pass_onboarding!(mood: "talk")
  end

  it "renders app-mobile-tabbar OUTSIDE app-header on mobile" do
    page.current_window.resize_to(390, 844)
    visit root_path

    # 1. partial реально рендерится
    expect(page).to have_css("nav.app-mobile-tabbar", visible: :all)

    # 2. он НЕ внутри <header>, а direct child <body>
    parent_tag = page.evaluate_script(
      "(function(){ var el = document.querySelector('.app-mobile-tabbar'); " \
      "return el ? el.parentElement.tagName : null; })()"
    )
    expect(parent_tag).to eq("BODY")

    # 3. позиционирован на дне viewport (CSS bottom: 0; position: fixed)
    rect = page.evaluate_script(
      "(function(){ var el = document.querySelector('.app-mobile-tabbar'); " \
      "if (!el) return null; var r = el.getBoundingClientRect(); " \
      "var cs = getComputedStyle(el); " \
      "return { top: r.top, bottom: r.bottom, position: cs.position, display: cs.display }; })()"
    )

    expect(rect["position"]).to eq("fixed")
    expect(rect["display"]).to eq("flex")
    expect(rect["bottom"]).to be >= 820
    expect(rect["top"]).to be >= 700
  end

  it "hides app-mobile-tabbar on desktop and shows app-tabbar pills inside header" do
    page.current_window.resize_to(1280, 800)
    visit root_path

    mobile_visible = page.evaluate_script(
      "(function(){ var el = document.querySelector('.app-mobile-tabbar'); " \
      "return el ? getComputedStyle(el).display : 'absent'; })()"
    )
    expect(mobile_visible).to eq("none")

    pills_parent = page.evaluate_script(
      "(function(){ var el = document.querySelector('.app-tabbar'); " \
      "if (!el) return null; var h = el.closest('header.app-header'); " \
      "return h ? h.tagName : null; })()"
    )
    expect(pills_parent).to eq("HEADER")
  end
end
