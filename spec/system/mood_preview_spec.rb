# frozen_string_literal: true

require "rails_helper"

# Live preview настроения на формах (onboarding & profile/edit).
# Проверяем:
#   - при клике на mood-card `body[data-mood]` меняется СРАЗУ,
#     не дожидаясь сабмита формы;
#   - при переходе на другую страницу без сабмита оригинальный
#     mood восстанавливается (иначе фон в остальном приложении
#     перестал бы соответствовать сохранённому настроению);
#   - CSS-переменные origin (--vt-origin-x/y/radius) выставляются —
#     именно они делают radial-bloom анимацию.
RSpec.describe "Mood live preview", type: :system, js: true do
  describe "onboarding/mood" do
    before do
      visit age_onboarding_path
      confirm_age_via_choice_card!
      click_button I18n.t("onboarding.age.submit")
      expect(page).to have_current_path(mood_onboarding_path, ignore_query: true)
    end

    it "обновляет body[data-mood] при клике на карточку (без submit)" do
      find("label.mood-card", text: I18n.t("onboarding.mood.moods.flirt")).click

      expect(page).to have_css("body[data-mood='flirt']")
      # Сам submit ещё не был нажат — URL остался прежним.
      expect(page).to have_current_path(mood_onboarding_path, ignore_query: true)
    end

    it "выставляет CSS-vars точки клика для radial-mask анимации" do
      find("label.mood-card", text: I18n.t("onboarding.mood.moods.quiet")).click

      # `getComputedStyle` на :root, чтобы получить вычисленные custom-properties,
      # т.к. controller записывает их через `documentElement.style.setProperty`.
      x = evaluate_script("getComputedStyle(document.documentElement).getPropertyValue('--vt-origin-x')").to_s.strip
      y = evaluate_script("getComputedStyle(document.documentElement).getPropertyValue('--vt-origin-y')").to_s.strip
      r = evaluate_script("getComputedStyle(document.documentElement).getPropertyValue('--vt-radius')").to_s.strip

      expect(x).to match(/\d+(\.\d+)?px/)
      expect(y).to match(/\d+(\.\d+)?px/)
      expect(r).to match(/\d+(\.\d+)?px/)
    end
  end

  describe "profile/edit" do
    before do
      enable_qa_mode!
      pass_onboarding!(mood: "talk", tags: %w[books])
      visit edit_profile_path
      expect(page).to have_css("body[data-mood='talk']")
    end

    it "переключает фон мгновенно и НЕ сохраняет, если пользователь покинул страницу" do
      find("label.mood-card", text: I18n.t("onboarding.mood.moods.argue")).click
      expect(page).to have_css("body[data-mood='argue']")

      # Уходим без сабмита: восстановление исходного mood выполняется
      # в onTurboCache (Turbo всегда снимает before-cache snapshot).
      visit root_path

      expect(page).to have_css("body[data-mood='talk']")
      me = User.where.not(anon_id: nil).order(:created_at).last
      expect(me.mood).to eq("talk")
    end

    it "сохраняет новое настроение после нажатия submit" do
      find("label.mood-card", text: I18n.t("onboarding.mood.moods.sad")).click
      click_button I18n.t("profile.edit.submit")

      expect(page).to have_css("body[data-mood='sad']")
      me = User.where.not(anon_id: nil).order(:created_at).last
      expect(me.mood).to eq("sad")
    end
  end
end
