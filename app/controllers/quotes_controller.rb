# frozen_string_literal: true

# Отдаёт пул цитат для указанного настроения. Используется
# `mood_quote_controller.js` для ленивой загрузки 1000 строк без
# inline-эмбеда в HTML (экономия ~250КБ на каждом рендере страниц
# `/` и `/matching`).
class QuotesController < ApplicationController
  ALLOWED_MOODS = %w[talk argue quiet sad flirt].freeze
  CACHE_MAX_AGE = 1.hour.to_i

  def show
    mood = params[:mood]
    return head :not_found unless ALLOWED_MOODS.include?(mood)

    pool = I18n.t("mood_quotes.#{mood}", default: [])
    expires_in CACHE_MAX_AGE.seconds, public: true
    render json: { mood: mood, pool: pool }
  end
end
