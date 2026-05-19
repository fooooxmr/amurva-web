# frozen_string_literal: true

class LegalController < ApplicationController
  # Legal pages are public. We do not require an anon_id cookie for them —
  # users must be able to read the privacy policy *before* implicitly
  # accepting any cookies (ePrivacy compliance).
  skip_before_action :ensure_anon_id_cookie, only: %i[index show history]

  before_action :resolve_locale

  # Paths are pre-resolved at class-load to keep `params[:slug]` away from
  # any filesystem-join (security: prevents path traversal warning).
  LEGAL_DIR = Rails.root.join("app", "legal").freeze

  DOCUMENTS = {
    "imprint"              => { titles: { ru: "Об операторе",             en: "Imprint" },
                                paths: { ru: LEGAL_DIR.join("imprint.ru.md"),             en: LEGAL_DIR.join("imprint.en.md") } },
    "privacy-policy"       => { titles: { ru: "Политика конфиденциальности", en: "Privacy Policy" },
                                paths: { ru: LEGAL_DIR.join("privacy-policy.ru.md"),       en: LEGAL_DIR.join("privacy-policy.en.md") } },
    "terms-of-service"     => { titles: { ru: "Условия использования",     en: "Terms of Service" },
                                paths: { ru: LEGAL_DIR.join("terms-of-service.ru.md"),     en: LEGAL_DIR.join("terms-of-service.en.md") } },
    "community-guidelines" => { titles: { ru: "Правила сообщества",        en: "Community Guidelines" },
                                paths: { ru: LEGAL_DIR.join("community-guidelines.ru.md"), en: LEGAL_DIR.join("community-guidelines.en.md") } },
    "cookie-policy"        => { titles: { ru: "Cookie Policy",             en: "Cookie Policy" },
                                paths: { ru: LEGAL_DIR.join("cookie-policy.ru.md"),        en: LEGAL_DIR.join("cookie-policy.en.md") } },
    "age-policy"           => { titles: { ru: "Возрастная политика",       en: "Age & Safety Policy" },
                                paths: { ru: LEGAL_DIR.join("age-policy.ru.md"),           en: LEGAL_DIR.join("age-policy.en.md") } },
    "notice-and-takedown"  => { titles: { ru: "Жалобы (Notice & Takedown)", en: "Notice & Takedown" },
                                paths: { ru: LEGAL_DIR.join("notice-and-takedown.ru.md"),  en: LEGAL_DIR.join("notice-and-takedown.en.md") } },
    "transparency-report"  => { titles: { ru: "Transparency Report",       en: "Transparency Report" },
                                single_lang: true,
                                paths: { ru: LEGAL_DIR.join("transparency-report.md"),     en: LEGAL_DIR.join("transparency-report.md") } }
  }.freeze

  def index
    @documents = DOCUMENTS
  end

  def show
    slug = params[:slug]
    spec = DOCUMENTS[slug] or raise ActionController::RoutingError, "unknown legal doc"

    path = spec[:paths][@locale.to_sym] || spec[:paths][:ru]
    raise ActionController::RoutingError, "missing legal doc" unless File.exist?(path)

    @slug     = slug
    @title    = spec.dig(:titles, @locale.to_sym) || spec.dig(:titles, :en)
    @markdown = File.read(path)
    @html     = LegalRenderer.call(@markdown)
    @lastmod  = File.mtime(path)
  end

  # История версий документа. До запуска публичного transparency-flow'а
  # это — минималистичный snapshot: показываем текущую версию (она же
  # «v1.0»), дату последнего изменения файла и ссылку на git-history
  # репозитория (если задан `LEGAL_HISTORY_REPO_URL`). Это закрывает
  # обещание в Privacy Policy «история версий доступна по адресу
  # /legal/privacy-policy/history» — раньше route не существовало.
  def history
    slug = params[:slug]
    @spec = DOCUMENTS[slug] or raise ActionController::RoutingError, "unknown legal doc"

    path = @spec[:paths][@locale.to_sym] || @spec[:paths][:ru]
    raise ActionController::RoutingError, "missing legal doc" unless File.exist?(path)

    @slug    = slug
    @title   = @spec.dig(:titles, @locale.to_sym) || @spec.dig(:titles, :en)
    @lastmod = File.mtime(path)
    @repo_url = ENV["LEGAL_HISTORY_REPO_URL"].presence
  end

  private

  def resolve_locale
    requested = params[:locale]&.to_sym
    @locale = if I18n.available_locales.include?(requested)
                requested
    else
                I18n.default_locale
    end
  end
end
