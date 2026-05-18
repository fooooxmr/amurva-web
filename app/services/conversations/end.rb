# frozen_string_literal: true

module Conversations
  class End
    Result = Struct.new(:ok?, :error, :conversation, keyword_init: true)

    def self.success(conversation)
      Result.new(ok?: true, error: nil, conversation: conversation)
    end

    def self.failure(error)
      Result.new(ok?: false, error: error, conversation: nil)
    end

    def initialize(conversation_id:, actor_anon_id:, reason: "ended")
      @conversation_id = conversation_id.to_s
      @actor_anon_id = actor_anon_id.to_s
      @reason = reason.to_s
    end

    def call
      conversation = Conversation.find_by(id: @conversation_id)
      return self.class.failure(:not_found) unless conversation
      return self.class.failure(:forbidden) unless participant?(conversation)
      return self.class.success(conversation) if conversation.ended_at.present?

      conversation.update!(ended_at: Time.current, end_reason: @reason)
      broadcast_ended!(conversation)

      self.class.success(conversation)
    end

    private

    def participant?(conversation)
      [ conversation.peer_a_anon_id, conversation.peer_b_anon_id ].include?(@actor_anon_id)
    end

    def broadcast_ended!(conversation)
      payload = {
        event: "ended",
        conversation_id: conversation.id,
        reason: conversation.end_reason,
        actor_anon_id: @actor_anon_id
      }
      ConversationChannel.broadcast_to(conversation, payload)
    end
  end
end
