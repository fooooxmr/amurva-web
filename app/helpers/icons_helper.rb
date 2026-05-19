# frozen_string_literal: true

# Inline-SVG icons для chat-toolbar и других местах. Все SVG в одном
# модуле — гарантирует одинаковый stroke-width, viewBox, currentColor.
# Никаких внешних спрайтов или ассетов: каждая иконка ~150 байт inline,
# дешевле чем sprite-fetch + cache. `currentColor` — наследует цвет с
# родителя (например, `chat-toolbar__btn--report` красит её в `--danger`).
module IconsHelper
  CHAT_ICONS = {
    star_filled: '<path d="M12 17.27l5.18 3.04-1.37-5.94L20.5 10 14.45 9.5 12 4 9.55 9.5 3.5 10l4.69 4.37L6.82 20.31z"/>'.html_safe,
    star_outline: '<path d="M12 4.5l2.18 4.4 4.85.4-3.7 3.43 1.11 4.78L12 15.07 7.56 17.51l1.11-4.78L5 9.3l4.85-.4L12 4.5zm0-2.5L9.16 7.91 2.5 8.5l5.06 4.7L5.85 21 12 17.77 18.15 21l-1.71-7.8L21.5 8.5l-6.66-.59L12 2z" fill="none" stroke="currentColor" stroke-width="1.5"/>'.html_safe,
    flag: '<path d="M5 21V4h11l.4 2H21v10h-7.4l-.4-2H7v7H5z" fill="currentColor"/>'.html_safe,
    shield_off: '<path d="M12 2L4 5v6c0 5 3.4 9.6 8 11 1.7-.5 3.2-1.4 4.5-2.5L5.5 8.5C5.2 9.3 5 10.1 5 11 5 14.9 7.8 18 12 19.8c4.2-1.8 7-4.9 7-8.8 0-1.3-.3-2.5-.8-3.6L20 5l-8-3z" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round"/><path d="M3 3l18 18" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"/>'.html_safe,
    x_close: '<path d="M6 6l12 12M18 6L6 18" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>'.html_safe,
    refresh: '<path d="M4 12a8 8 0 0 1 14-5.3M20 12a8 8 0 0 1-14 5.3" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/><path d="M18 3v4h-4M6 21v-4h4" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>'.html_safe
  }.freeze

  # Вставляет inline-SVG с заданным content. Все иконки 24×24 viewBox.
  # `aria-hidden` — иконка декоративная; смысл несёт `aria-label`
  # родительской кнопки.
  def chat_icon(name, css_class: "chat-toolbar__icon-svg")
    content = CHAT_ICONS[name.to_sym] or raise ArgumentError, "Unknown icon: #{name}"

    content_tag(:svg,
      content,
      xmlns: "http://www.w3.org/2000/svg",
      viewBox: "0 0 24 24",
      width: 20,
      height: 20,
      class: css_class,
      "aria-hidden": true,
      fill: "currentColor")
  end
end
