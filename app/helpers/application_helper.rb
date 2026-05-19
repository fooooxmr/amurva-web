module ApplicationHelper
  def browser_title
    base = t("app.name")
    return base if @page_title.blank?

    "#{@page_title} · #{base}"
  end

  # Возвращает случайную ободряющую цитату под текущее настроение —
  # отображается рядом с лейблом «Настроение: …» на странице
  # поиска, чтобы скрасить ожидание (см. фидбэк 2026-05-19).
  # Локали: `config/locales/quotes.{ru,en}.yml`, ключ
  # `mood_quotes.<mood>` — массив строк.
  def mood_quote(mood)
    return nil if mood.blank?

    quotes = I18n.t("mood_quotes.#{mood}", default: [])
    return nil unless quotes.is_a?(Array) && quotes.any?

    quotes.sample
  end
end
