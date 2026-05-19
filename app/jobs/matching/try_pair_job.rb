# frozen_string_literal: true

module Matching
  class TryPairJob < ApplicationJob
    queue_as :default

    # Поддерживаем legacy-сигнатуру (`perform(mood)`) и новую — с явным
    # языком (`perform(mood, lang)`). Без `lang` дёргаем TryPair для
    # каждого из `User::LANGUAGES` — это безопасно: пустая очередь
    # просто вернёт nil за O(0). Так старые enqueued-jobs без `lang`
    # продолжат работать после деплоя.
    def perform(mood, lang = nil)
      if lang
        TryPair.new(mood: mood, lang: lang).call
      else
        User::LANGUAGES.each { |l| TryPair.new(mood: mood, lang: l).call }
      end
    end
  end
end
