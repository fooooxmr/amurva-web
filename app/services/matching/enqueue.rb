# frozen_string_literal: true

module Matching
  # Записывает пользователя в Redis ZSET'ы `match:{mood}:{lang}` —
  # по одному на каждый из его `languages`. Дубли по `(mood, lang)`
  # идемпотентны: ZADD просто обновит score.
  class Enqueue
    def initialize(mood:, user_id:, languages: nil, score: Time.current.to_f, redis: nil)
      @mood = mood.to_s
      @user_id = user_id.to_s
      # Backwards compat: если languages не указан — пушим в `:ru`
      # (legacy ключ, на котором жили старые users).
      @languages = Array(languages || User::DEFAULT_LANGUAGES).map(&:to_s)
      @score = score
      @redis = redis
    end

    def call
      @languages.each do |lang|
        client.zadd(key_for(lang), @score, @user_id)
      end
    end

    private

    def client
      @redis || Rails.application.config.redis
    end

    def key_for(lang)
      "match:#{@mood}:#{lang}"
    end
  end
end
