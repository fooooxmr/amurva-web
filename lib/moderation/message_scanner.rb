# frozen_string_literal: true

module Moderation
  class MessageScanner
    # Placeholder list; extend via config or DB later
    STOP_WORDS = [].freeze

    PHONE_PATTERN = /(?:\+?7|8)?[\s-]?\(?\d{3}\)?[\s-]?\d{3}[\s-]?\d{2}[\s-]?\d{2}/
    HANDLE_PATTERN = /@[\w._]{2,}/
    URL_PATTERN = %r{https?://}i

    def self.scan(text)
      reasons = []
      t = text.to_s

      STOP_WORDS.each do |word|
        w = word.to_s
        next if w.empty?

        reasons << :stop_word if t.downcase.include?(w.downcase)
      end

      reasons << :phone if t.match?(PHONE_PATTERN)
      reasons << :handle if t.match?(HANDLE_PATTERN)
      reasons << :url if t.match?(URL_PATTERN)

      reasons.uniq!
      ScanResult.new(decision: resolve_decision(reasons), reasons: reasons)
    end

    def self.resolve_decision(reasons)
      return :allow if reasons.empty?

      return :ban if reasons.include?(:stop_word) && reasons.include?(:url)

      return :block if reasons.include?(:stop_word)

      # PII-style hints without stop words
      return :warn if reasons.intersect?(%i[phone handle url])

      :allow
    end
  end
end
