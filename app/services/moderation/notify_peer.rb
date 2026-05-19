# frozen_string_literal: true

module Moderation
  # Broadcasts a non-blocking safety warning to the peer after anti-grooming flags.
  class NotifyPeer
    def initialize(conversation:, sender_anon_id:, reasons:, mid: nil)
      @conversation = conversation
      @sender_anon_id = sender_anon_id.to_s
      @reasons = Array(reasons)
      @mid = mid
    end

    def call
      peer_id = peer_anon_id
      return unless peer_id

      code = @reasons.first.to_s
      ConversationChannel.broadcast_to(
        @conversation,
        {
          event: "moderation_warning",
          conversation_id: @conversation.id,
          target: peer_id,
          code: code,
          mid: @mid,
          message: I18n.t("conversations.moderation_warnings.#{code}", default: I18n.t("conversations.moderation_warnings.default"))
        }
      )
    end

    private

    def peer_anon_id
      if @conversation.peer_a_anon_id == @sender_anon_id
        @conversation.peer_b_anon_id
      else
        @conversation.peer_a_anon_id
      end
    end
  end
end
