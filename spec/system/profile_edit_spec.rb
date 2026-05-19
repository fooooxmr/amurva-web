# frozen_string_literal: true

require "rails_helper"

# Covers E10 — Profile editor. Onboarded user can change mood, tags
# and bio without going through onboarding again.
# С момента перехода на auto-save «Сохранить» больше нет — поля
# сохраняются по клику/вводу. Индикатор показывает ТОЛЬКО ошибку
# (по запросу пользователя «сохраняем/сохранено» убрано).
RSpec.describe "Profile editor", type: :system, js: true do
  it "сохраняет mood / tag / bio / language автоматически без кнопки submit" do
    enable_qa_mode!
    pass_onboarding!(mood: "talk", tags: %w[books])

    visit edit_profile_path
    expect(page).to have_content(I18n.t("profile.edit.title"))

    # Mood
    find("label.mood-card", text: I18n.t("onboarding.mood.moods.quiet")).click
    # Auto-save: проверяем РЕЗУЛЬТАТ — модель должна обновиться,
    # никаких визуальных индикаторов «сохраняем/сохранено» нет.
    me = User.where.not(anon_id: nil).order(:created_at).last
    Timeout.timeout(5) { sleep(0.1) until me.reload.mood == "quiet" }
    expect(me.mood).to eq("quiet")

    # Tag (games)
    find("label.tag-option", text: I18n.t("onboarding.tags.options.games")).click
    Timeout.timeout(5) { sleep(0.1) until me.reload.interest_tags.include?("games") }
    expect(me.interest_tags).to include("games")

    # Language (en)
    find("label.tag-option", text: I18n.t("languages.en")).click
    Timeout.timeout(5) { sleep(0.1) until me.reload.preferred_languages.include?("en") }
    expect(me.preferred_languages).to include("en")

    # Bio (debounce 400ms + сервер; даём запас).
    fill_in "profile_bio", with: "I read books on rainy nights."
    Timeout.timeout(5) { sleep(0.1) until me.reload.bio == "I read books on rainy nights." }
    expect(me.bio).to eq("I read books on rainy nights.")
  end

  it "переключает mood и тему интерфейса — accent зависит от mood (по дизайну)" do
    enable_qa_mode!
    pass_onboarding!(mood: "talk", tags: [])
    visit edit_profile_path

    # --accent выставлен per-mood ПРАВИЛАМИ для `body.app-body[data-mood]`,
    # поэтому читаем именно с body, а не с :root (там лежит дефолт).
    accent_talk = page.evaluate_script(
      "getComputedStyle(document.body).getPropertyValue('--accent').trim()"
    )

    find("label.mood-card", text: I18n.t("onboarding.mood.moods.quiet")).click
    expect(page).to have_css("body[data-mood='quiet']")

    # mood-bloom transition длится ~420ms — даём ему завершиться,
    # чтобы прочитать уже новое значение --accent.
    sleep 0.6
    accent_quiet = page.evaluate_script(
      "getComputedStyle(document.body).getPropertyValue('--accent').trim()"
    )

    # У `talk` и `quiet` разные accent'ы (см. amurva-ui.css per-mood
    # правила). Это и есть та самая «смена темы по настроению».
    expect(accent_quiet).not_to eq(accent_talk)
  end

  it "показывает legal-strip со ссылкой на Privacy и DSR" do
    enable_qa_mode!
    pass_onboarding!(mood: "talk", tags: [])
    visit edit_profile_path

    within(".profile-legal-strip") do
      expect(page).to have_link(I18n.t("profile.edit.legal.privacy"),
        href: legal_document_path(slug: "privacy-policy"))
      expect(page).to have_link(I18n.t("profile.edit.legal.dsr"),
        href: new_dsr_request_path)
    end
  end
end
