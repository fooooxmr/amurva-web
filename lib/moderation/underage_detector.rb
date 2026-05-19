# frozen_string_literal: true

module Moderation
  # Детектор само-объявления возраста <18. Сканирует одиночный
  # текст сообщения; если совпало — это критический инцидент: возрастная
  # политика Amurva 18+ запрещает несовершеннолетним пользоваться
  # сервисом (см. `legal/age-policy.md` + REPORT Act 2024).
  #
  # В отличие от AntiGrooming, который смотрит окно сообщений и просто
  # «флажит» подозрительные паттерны, здесь мы реагируем сразу на одно
  # сообщение и эскалируем в `HandleUnderageReport` (создание Report'а
  # + temp-ban + alert модератору).
  #
  # Только positive patterns (само-объявление). Описание "мне 18" или
  # "ему 16" про третье лицо НЕ ловим — для этого есть отдельный
  # grooming-детектор.
  class UnderageDetector
    PATTERNS = [
      # RU: «мне 14», «мне 17 лет», «мне всего 15», «я школьник», «я в 9 классе»
      /\bмне\s+(?:всего\s+)?(?:1[0-7]|[5-9])\s*(?:лет|года|год)?\b/i,
      /\bя\s+(?:еще\s+|ещё\s+)?(?:школьник|школьница)\b/i,
      /\bя\s+несовершеннолетн[яий\w]*\b/i,
      /\bя\s+в\s+(?:[5-9]|1[01])\s*классе\b/i,
      /\bу\s+меня\s+(?:1[0-7])\s*(?:лет|года|год)\b/i,

      # EN: "i'm 16", "i am 14 years old", "i'm a minor", "i'm underage"
      /\bi['' ]?(?:am|m)\s+(?:1[0-7]|[5-9])\b(?:\s*(?:years?|y\.?o\.?))?/i,
      /\bi['' ]?(?:am|m)\s+(?:a\s+)?minor\b/i,
      /\bi['' ]?(?:am|m)\s+under(?:age|\s+18)\b/i
    ].freeze

    class Result
      attr_reader :reasons, :detected

      def initialize(detected:, reasons:)
        @detected = detected
        @reasons = reasons
      end

      def detected? = @detected
    end

    class << self
      def scan(text)
        t = text.to_s
        reasons = []
        PATTERNS.each_with_index do |pattern, idx|
          reasons << :"underage_pattern_#{idx}" if t.match?(pattern)
        end
        Result.new(detected: reasons.any?, reasons: reasons)
      end
    end
  end
end
