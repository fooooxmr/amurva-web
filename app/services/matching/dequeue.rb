# frozen_string_literal: true

module Matching
  # Снимает пользователя со ВСЕХ языковых очередей по mood'у.
  # Используется и при ручном «Отменить поиск», и после успешного
  # `TryPair`, чтобы один и тот же anon_id не висел в `:en` после
  # того, как его уже спарили через `:ru`.
  class Dequeue
    def initialize(mood:, user_id:, languages: nil, redis: nil)
      @mood = mood.to_s
      @user_id = user_id.to_s
      @languages = Array(languages || User::LANGUAGES).map(&:to_s)
      @redis = redis
    end

    def call
      @languages.each do |lang|
        client.zrem("match:#{@mood}:#{lang}", @user_id)
      end
    end

    private

    def client
      @redis || Rails.application.config.redis
    end
  end
end
