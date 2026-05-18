# frozen_string_literal: true

module Moderation
  class MessageScanner
    PHONE_PATTERN = /(?:\+?7|8)?[\s-]?\(?\d{3}\)?[\s-]?\d{3}[\s-]?\d{2}[\s-]?\d{2}/
    HANDLE_PATTERN = /@[\w._]{2,}/
    URL_PATTERN = %r{https?://}i

    CATEGORY_DECISIONS = {
      "csam_slang" => :ban,
      "extremism" => :ban,
      "threats" => :block,
      "scam_patterns" => :block
    }.freeze

    class << self
      def scan(text)
        reasons = []
        t = text.to_s
        stop_decision = scan_stop_words(t, reasons)
        return ScanResult.new(decision: stop_decision, reasons: reasons) if stop_decision

        reasons << :phone if t.match?(PHONE_PATTERN)
        reasons << :handle if t.match?(HANDLE_PATTERN)
        reasons << :url if t.match?(URL_PATTERN)

        reasons.uniq!
        ScanResult.new(decision: resolve_decision(reasons), reasons: reasons)
      end

      private

      def scan_stop_words(text, reasons)
        normalized = text.downcase
        strongest = nil

        StopWordList.categories.each do |category, data|
          category_reason = :"stop_#{category}"
          matched = phrase_hit?(normalized, data["phrases"]) || pattern_hit?(text, data["patterns"])
          next unless matched

          reasons << category_reason
          decision = CATEGORY_DECISIONS.fetch(category, :block)
          strongest = decision if stronger?(decision, strongest)
        end

        strongest
      end

      def phrase_hit?(normalized, phrases)
        Array(phrases).any? do |phrase|
          p = phrase.to_s.downcase
          p.present? && normalized.include?(p)
        end
      end

      def pattern_hit?(text, patterns)
        utf8_text = text.to_s.dup.force_encoding(Encoding::UTF_8)

        Array(patterns).any? do |pattern|
          regex = Regexp.new(pattern.to_s.encode(Encoding::UTF_8))
          utf8_text.match?(regex)
        rescue RegexpError => e
          Rails.logger.warn("[MessageScanner] bad pattern #{pattern.inspect}: #{e.message}")
          false
        end
      end

      def stronger?(candidate, current)
        return true if current.nil?

        rank = { allow: 0, warn: 1, block: 2, ban: 3 }
        rank.fetch(candidate, 0) > rank.fetch(current, 0)
      end

      def resolve_decision(reasons)
        return :allow if reasons.empty?

        return :pii if reasons.intersect?(%i[phone handle url])

        :allow
      end
    end
  end
end
