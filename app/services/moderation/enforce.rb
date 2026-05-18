# frozen_string_literal: true

module Moderation
  # Applies automated moderation outcomes (ban, flag) for sentinel matches.
  class Enforce
    PERMANENT_BAN = 10.years

    def initialize(sender_anon_id:, conversation:, body:, reasons:, decision:)
      @sender_anon_id = sender_anon_id.to_s
      @conversation = conversation
      @body = body.to_s
      @reasons = Array(reasons)
      @decision = decision
    end

    def call
      case @decision
      when :ban
        apply_ban!
      when :block
        flag_message!("stop_word_block")
      end
    end

    private

    def apply_ban!
      user = User.find_by(anon_id: @sender_anon_id)
      return unless user

      user.update!(
        banned_until: PERMANENT_BAN.from_now,
        abuse_score: user.abuse_score + 100
      )

      flag_message!("sentinel_ban")
      record_action!("ban")
      @conversation.update!(flagged: true) if @conversation.respond_to?(:flagged=)
    end

    def flag_message!(reason)
      FlaggedMessage.create!(
        conversation_id: @conversation.id,
        sender_anon_id: @sender_anon_id,
        body_ciphertext: Anonymity::MessageCipher.encrypt(@body),
        reason: reason,
        flagged_at: Time.current
      )
    end

    def record_action!(action)
      ModerationAction.create!(
        target_anon_id: @sender_anon_id,
        action: action,
        actor_type: "system",
        reason: @reasons.join(","),
        metadata: { conversation_id: @conversation.id }
      )
    end
  end
end
