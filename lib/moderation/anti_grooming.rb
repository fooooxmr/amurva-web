# frozen_string_literal: true

module Moderation
  class AntiGrooming
    # Stub patterns for age-related Russian phrasing (first ~10 messages context)
    STUB_PATTERNS = [
      /сколько\s+тебе\s+лет/i,
      /сколько\s+лет/i,
      /твой\s+возраст/i,
      /какой\s+ты\s+класс/i
    ].freeze

    def self.check(messages)
      texts = Array(messages).first(10).map(&:to_s).join("\n")
      matched = STUB_PATTERNS.any? { |pattern| texts.match?(pattern) }

      if matched
        ScanResult.new(decision: :warn, reasons: [ :age_related_phrase_stub ])
      else
        ScanResult.new(decision: :allow, reasons: [])
      end
    end
  end
end
