# frozen_string_literal: true

module Moderation
  class AntiGrooming
    MESSAGE_WINDOW = 10
    PHOTO_REQUEST_WINDOW = 5

    AGE_PATTERNS = [
      /\b(?:1[0-7])\s*(?:лет|года|год)\b/i,
      /\bшкольник\w*\b/i,
      /\bшкольниц\w*\b/i,
      /\b9\s*класс\b/i,
      /\bмне\s+(?:1[0-7])\b/i
    ].freeze

    PHOTO_PATTERNS = [
      /скинь\s+фото/i,
      /\bселфи\b/i,
      /как\s+ты\s+выглядишь/i,
      /покажи\s+(?:себя|лицо)/i
    ].freeze

    SOCIAL_PATTERNS = [
      /\bwhatsapp\b/i,
      /\bватсап\w*\b/i,
      /\bтелег[аеу]?\b/i,
      /\bинст(?:аграм)?\b/i,
      /tg:\s*@/i
    ].freeze

    MEETING_PATTERNS = [
      /встретимся/i,
      /увидимся\s+(?:сегодня|завтра)/i,
      /приезжай/i
    ].freeze

    class << self
      # @param messages [Array<Hash>] recent store payloads with :sender, :body
      # @param sender_anon_id [String] author of the latest message
      def check(messages, sender_anon_id:)
        sender_lines = Array(messages)
                         .select { |m| m[:sender].to_s == sender_anon_id.to_s }
                         .first(MESSAGE_WINDOW)
                         .map { |m| m[:body].to_s }

        return ScanResult.new(decision: :allow, reasons: []) if sender_lines.empty?

        combined = sender_lines.join("\n")
        reasons = []

        reasons << :minor_age_mention if AGE_PATTERNS.any? { |p| combined.match?(p) }

        early = sender_lines.first(PHOTO_REQUEST_WINDOW).join("\n")
        reasons << :photo_request_early if PHOTO_PATTERNS.any? { |p| early.match?(p) }

        reasons << :off_platform_contact if SOCIAL_PATTERNS.any? { |p| combined.match?(p) }
        reasons << :early_meetup_request if MEETING_PATTERNS.any? { |p| combined.match?(p) }

        if reasons.any?
          ScanResult.new(decision: :flag, reasons: reasons.uniq)
        else
          ScanResult.new(decision: :allow, reasons: [])
        end
      end
    end
  end
end
