# frozen_string_literal: true

class User < ApplicationRecord
  MOODS = %w[talk argue quiet sad flirt].freeze

  # На каких языках пользователь готов общаться. Юзер выбирает 1-N,
  # очередь матчинга шарится между языками: при `Enqueue` человек
  # попадает в ZSET'ы `match:{mood}:{lang}` для каждого языка, а
  # `TryPair` отбирает кандидатов с пересечением `preferred_languages`.
  # `ru` исторически был дефолтом (legacy `match:{mood}:ru`), мы
  # сохраняем его как fallback для существующих сессий.
  LANGUAGES = %w[ru en be uk].freeze
  DEFAULT_LANGUAGES = %w[ru].freeze

  # Прозрачность фонового арта для каждого настроения. Значения
  # синхронизированы с CSS-правилом `body.app-body[data-mood="X"]`
  # в `amurva-ui.css`. Хранятся тут, чтобы `mood-preview` (bloom
  # overlay) мог сразу выставить нужную opacity и не было «мерцания»
  # в финале анимации, когда overlay уходит, а ::before остаётся.
  MOOD_ART_OPACITY = {
    "talk" => 0.62,
    "argue" => 0.55,
    "quiet" => 0.65,
    "sad" => 0.58,
    "flirt" => 0.55
  }.freeze

  ULID_FORMAT = /\A[0-7][0-9A-HJKMNP-TV-Z]{25}\z/i.freeze

  BIO_MAX = 280

  has_many :favorites, primary_key: :anon_id, foreign_key: :user_anon_id,
                       inverse_of: :user, dependent: :destroy

  validates :anon_id, presence: true, uniqueness: true
  validates :nickname, presence: true
  validates :nickname_seed, presence: true
  validates :locale, presence: true
  validates :mood, inclusion: { in: MOODS }, allow_blank: true
  validates :bio, length: { maximum: BIO_MAX }, allow_blank: true
  validate :interest_tags_are_strings
  validate :preferred_languages_are_valid

  def age_confirmed?
    age_confirmed && age_confirmed_at.present?
  end

  def banned?
    banned_until.present? && banned_until > Time.current
  end

  # Стоит ли пользователь сейчас в очереди матчинга? Заглядываем в тот
  # же Redis ZSET, в который пишет `Matching::Enqueue`, и считаем
  # пользователя «ищущим», если его anon_id ЕЩЁ в любой из языковых
  # очередей. С language matching мы дублируем ID в `match:{mood}:{lang}`
  # для каждого из `preferred_languages` — пользователь «ищет» пока
  # есть запись хоть в одном.
  def matching?
    return false if mood.blank?

    redis = Rails.application.config.redis
    effective_languages.any? { |lang| redis.zscore("match:#{mood}:#{lang}", anon_id).present? }
  end

  # Нормализованный список языков пользователя для матчинга. Гарантирует,
  # что:
  # - всегда вернётся массив;
  # - вне `LANGUAGES` записи отфильтруются (защита от старых данных);
  # - пустой список не приводит к «зависанию в очереди» — fallback на
  #   `DEFAULT_LANGUAGES`.
  def effective_languages
    list = Array(preferred_languages).map(&:to_s).select { |l| LANGUAGES.include?(l) }
    list.presence || DEFAULT_LANGUAGES
  end

  private

  def interest_tags_are_strings
    return if interest_tags.blank?

    unless interest_tags.is_a?(Array) && interest_tags.all? { |x| x.is_a?(String) }
      errors.add(:interest_tags, :invalid)
    end
  end

  def preferred_languages_are_valid
    return if preferred_languages.blank?

    unless preferred_languages.is_a?(Array)
      errors.add(:preferred_languages, :invalid)
      return
    end

    bad = preferred_languages.reject { |l| LANGUAGES.include?(l.to_s) }
    errors.add(:preferred_languages, :invalid) if bad.any?
    errors.add(:preferred_languages, :blank) if preferred_languages.empty?
  end
end
