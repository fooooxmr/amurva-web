# frozen_string_literal: true

module Messages
  # E11.3: удаление собственного сообщения.
  #
  # Два режима:
  #   - "self": убираем сообщение из своей ленты, у peer'а остаётся.
  #     Реализуется через `deletions_self` set в Redis +
  #     `PersistentMessage#hidden_for` в PG.
  #   - "all":  soft-delete для всех. Контент заменяется placeholder'ом,
  #     reply-quote'ы на это сообщение сохраняют якорь (mid не пропадает).
  #     Только sender может удалить «для всех», и только в окне
  #     `DELETE_ALL_WINDOW`.
  class Delete
    SCOPES = %w[self all].freeze
    DELETE_ALL_WINDOW = 1.hour

    Result = Struct.new(:ok?, :error, :payload, keyword_init: true)

    def self.success(payload)
      Result.new(ok?: true, error: nil, payload: payload)
    end

    def self.failure(error)
      Result.new(ok?: false, error: error, payload: nil)
    end

    def initialize(conversation_id:, mid:, anon_id:, scope:, redis: nil)
      @conversation_id = conversation_id.to_s
      @mid     = mid.to_s
      @anon_id = anon_id.to_s
      @scope   = scope.to_s
      @redis   = redis
    end

    def call
      return self.class.failure(:invalid_scope) unless SCOPES.include?(@scope)

      conversation = Conversation.find_by(id: @conversation_id)
      return self.class.failure(:conversation_not_found) unless conversation
      return self.class.failure(:forbidden) unless participant?(conversation)

      target = locate(conversation)
      return self.class.failure(:not_found) unless target

      if @scope == "all"
        return self.class.failure(:forbidden) if target[:sender] != @anon_id
        if target[:created_at] && Time.current - target[:created_at] > DELETE_ALL_WINDOW
          return self.class.failure(:delete_all_window_expired)
        end
      end

      apply!(conversation)

      payload = {
        event: "message_deleted",
        conversation_id: @conversation_id,
        mid: @mid,
        scope: @scope,
        actor: @anon_id
      }
      # «Delete for self» peer'у не нужен — нечего обновлять.
      ConversationChannel.broadcast_to(conversation, payload) if @scope == "all"

      self.class.success(payload)
    end

    private

    def participant?(conversation)
      [ conversation.peer_a_anon_id, conversation.peer_b_anon_id ].include?(@anon_id)
    end

    def locate(conversation)
      if conversation.persistent?
        pm = PersistentMessage.find_by(mid: @mid, conversation_id: conversation.id)
        return nil unless pm
        return { sender: pm.sender_anon_id, created_at: pm.created_at }
      end

      raw = store.recent(limit: 500).reverse.find { |m| m[:id].to_s == @mid }
      return nil unless raw

      { sender: raw[:sender], created_at: parse_at(raw[:at]) }
    end

    def apply!(conversation)
      ActiveRecord::Base.transaction do
        if conversation.persistent?
          pm = PersistentMessage.find_by(mid: @mid, conversation_id: conversation.id)
          if @scope == "all"
            pm.update!(deleted_at: Time.current, body: nil)
          else
            pm.hide_for(@anon_id)
            pm.save!
          end
        end

        if @scope == "all"
          key = Messages::EditOverlay.deletions_all_key(@conversation_id)
          client.sadd(key, @mid)
          client.expire(key, Messages::Store::ACTIVE_TTL.to_i)
        else
          key = Messages::EditOverlay.deletions_self_key(@conversation_id, @anon_id)
          client.sadd(key, @mid)
          client.expire(key, Messages::Store::ACTIVE_TTL.to_i)
        end
      end
    end

    def parse_at(raw)
      Time.iso8601(raw.to_s)
    rescue ArgumentError, TypeError
      Time.current
    end

    def store
      Messages::Store.new(@conversation_id, redis: @redis)
    end

    def client
      @redis || Rails.application.config.redis
    end
  end
end
