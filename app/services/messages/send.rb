# frozen_string_literal: true

module Messages
  # Validates message text, persists to Redis list, broadcasts to websocket subscribers.
  class Send
    MAX_BODY_BYTES = 4_096

    Result = Struct.new(:ok?, :error, :payload, keyword_init: true)

    def self.success(payload)
      Result.new(ok?: true, error: nil, payload: payload)
    end

    def self.failure(error)
      Result.new(ok?: false, error: error, payload: nil)
    end

    def initialize(conversation_id:, sender_anon_id:, body:, redis: nil)
      @conversation_id = conversation_id.to_s
      @sender_anon_id = sender_anon_id.to_s
      @body = body.to_s
      @redis = redis
    end

    def call
      conversation = Conversation.find_by(id: @conversation_id)
      return self.class.failure(:conversation_not_found) unless conversation

      unless participant?(conversation)
        return self.class.failure(:forbidden)
      end

      if conversation.ended_at.present?
        return self.class.failure(:conversation_ended)
      end

      reason = scan(@body)
      return self.class.failure(reason) if reason

      store.append(sender_anon_id: @sender_anon_id, body: @body)

      payload = {
        event: "message",
        conversation_id: @conversation_id,
        sender: @sender_anon_id,
        body: @body,
        at: Time.current.iso8601
      }
      ConversationChannel.broadcast_to(conversation, payload)

      self.class.success(payload)
    end

    private

    def participant?(conversation)
      [ conversation.peer_a_anon_id, conversation.peer_b_anon_id ].include?(@sender_anon_id)
    end

    def store
      Messages::Store.new(@conversation_id, redis: @redis)
    end

    # @return [Symbol, nil] rejection reason or nil when allowed
    def scan(body)
      stripped = body.strip
      return :blank if stripped.empty?
      return :too_long if stripped.bytesize > MAX_BODY_BYTES

      result = Moderation::MessageScanner.scan(stripped)
      return :blocked if result.block? || result.ban?
      return :warn if result.warn?

      nil
    end
  end
end
