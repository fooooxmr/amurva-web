# frozen_string_literal: true

module Messages
  # Атомарный toggle реакции: добавить если нет, убрать если уже есть.
  # Возвращает Result со снимком актуальных реакций на сообщение
  # после toggle'а, чтобы вызывающий мог сразу же broadcast'нуть его
  # всем участникам (без второго round-trip'а).
  class ToggleReaction
    Result = Struct.new(:ok?, :error, :state, keyword_init: true)

    def self.success(state)
      Result.new(ok?: true, error: nil, state: state)
    end

    def self.failure(error)
      Result.new(ok?: false, error: error, state: nil)
    end

    def initialize(conversation:, mid:, anon_id:, emoji:)
      @conversation = conversation
      @mid = mid.to_s
      @anon_id = anon_id.to_s
      @emoji = emoji.to_s
    end

    def call
      return self.class.failure(:invalid_emoji) unless MessageReaction::EMOJIS.include?(@emoji)
      return self.class.failure(:forbidden) unless participant?
      return self.class.failure(:mid_required) if @mid.blank?

      existing = MessageReaction.find_by(
        mid: @mid,
        anon_id: @anon_id,
        emoji: @emoji
      )

      if existing
        existing.destroy
      else
        MessageReaction.create!(
          mid: @mid,
          anon_id: @anon_id,
          emoji: @emoji,
          conversation_id: @conversation.id
        )
      end

      self.class.success(snapshot)
    rescue ActiveRecord::RecordInvalid => e
      self.class.failure(e.message)
    end

    # @return [Hash{emoji => count}] актуальное состояние всех реакций
    # на это сообщение
    def snapshot
      MessageReaction
        .for_mid(@mid)
        .group(:emoji)
        .count
    end

    private

    def participant?
      [ @conversation.peer_a_anon_id, @conversation.peer_b_anon_id ].include?(@anon_id)
    end
  end
end
