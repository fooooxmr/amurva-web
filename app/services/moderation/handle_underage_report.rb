# frozen_string_literal: true

module Moderation
  # Эскалация авто-детекта underage в админ-инцидент. Создаём
  # системный `Report` с reason="underage_self_report", вешаем
  # temp-ban на пользователя (24 часа — пока модератор не
  # подтвердит/опровергнет), логируем `ModerationAction`. Админ
  # видит этот report'a в pending-очереди в админке.
  #
  # Атомарность: всё в одной транзакции — либо все артефакты
  # создаются, либо ничего (например, валидация Report упала).
  class HandleUnderageReport
    AUTO_BAN_DURATION = 24.hours

    def initialize(sender_anon_id:, conversation:, body:, reasons:)
      @sender_anon_id = sender_anon_id.to_s
      @conversation = conversation
      @body = body.to_s
      @reasons = Array(reasons)
    end

    def call
      ActiveRecord::Base.transaction do
        create_report!
        apply_temp_ban!
        flag_message!
        record_action!
      end
    end

    private

    def create_report!
      Report.create!(
        reporter_anon_id: Report::SYSTEM_REPORTER,
        target_anon_id: @sender_anon_id,
        conversation_id: @conversation.id,
        reason: "underage_self_report",
        status: "pending"
      )
    end

    def apply_temp_ban!
      user = User.find_by(anon_id: @sender_anon_id)
      return unless user

      user.update!(
        banned_until: AUTO_BAN_DURATION.from_now,
        abuse_score: user.abuse_score + 200
      )
    end

    def flag_message!
      FlaggedMessage.create!(
        conversation_id: @conversation.id,
        sender_anon_id: @sender_anon_id,
        body_ciphertext: Anonymity::MessageCipher.encrypt(@body),
        reason: "underage_self_report",
        flagged_at: Time.current
      )
      @conversation.update!(flagged: true) if @conversation.respond_to?(:flagged=)
    end

    def record_action!
      ModerationAction.create!(
        target_anon_id: @sender_anon_id,
        action: "auto_temp_ban",
        actor_type: "system",
        reason: "underage_self_report:#{@reasons.join(',')}",
        metadata: {
          conversation_id: @conversation.id,
          ban_duration_hours: AUTO_BAN_DURATION.in_hours.to_i
        }
      )
    end
  end
end
