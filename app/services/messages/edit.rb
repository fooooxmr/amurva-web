# frozen_string_literal: true

module Messages
  # E11.3: правка собственного сообщения в окне `EDIT_WINDOW`.
  # Работает и для эфемерных (Redis), и для долгоживущих (PG) чатов:
  #   - PG: обновляем `body_ciphertext` + `edited_at`.
  #   - Redis: пишем новый body в `conv:<id>:edits` hash (mid → body).
  #     `Messages::Store#recent` накладывает этот override при чтении.
  #
  # Broadcast: `{event: "message_edited", mid, body, edited_at}`. Если
  # сообщение прошло sentinel-скан и упёрлось в ban — возвращаем `:banned`,
  # как и обычный Send, и НЕ применяем правку (старый текст остаётся).
  class Edit
    EDIT_WINDOW = 15.minutes
    MAX_BODY_BYTES = 4_096

    Result = Struct.new(:ok?, :error, :payload, keyword_init: true)

    def self.success(payload)
      Result.new(ok?: true, error: nil, payload: payload)
    end

    def self.failure(error)
      Result.new(ok?: false, error: error, payload: nil)
    end

    def initialize(conversation_id:, mid:, anon_id:, body:, redis: nil)
      @conversation_id = conversation_id.to_s
      @mid     = mid.to_s
      @anon_id = anon_id.to_s
      @body    = body.to_s
      @redis   = redis
    end

    def call
      conversation = Conversation.find_by(id: @conversation_id)
      return self.class.failure(:conversation_not_found) unless conversation
      return self.class.failure(:forbidden) unless participant?(conversation)

      stripped = @body.strip
      return self.class.failure(:blank) if stripped.empty?
      return self.class.failure(:too_long) if stripped.bytesize > MAX_BODY_BYTES

      target = locate(conversation)
      return self.class.failure(:not_found) unless target
      return self.class.failure(:forbidden) if target[:sender] != @anon_id
      return self.class.failure(:edit_window_expired) if too_old?(target[:created_at])
      return self.class.failure(:deleted) if target[:deleted]

      # Modeл sentinel: те же правила, что и для отправки.
      scan = Moderation::MessageScanner.scan(stripped)
      if scan.ban? || scan.block?
        Moderation::Enforce.new(
          sender_anon_id: @anon_id,
          conversation: conversation,
          body: stripped,
          reasons: scan.reasons,
          decision: scan.decision
        ).call
        return self.class.failure(scan.ban? ? :banned : :blocked)
      end

      apply!(conversation, stripped)

      payload = {
        event: "message_edited",
        conversation_id: @conversation_id,
        mid: @mid,
        body: stripped,
        edited_at: Time.current.iso8601
      }
      ConversationChannel.broadcast_to(conversation, payload)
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
        return {
          sender: pm.sender_anon_id,
          created_at: pm.created_at,
          deleted: pm.deleted_at.present?,
          persistent: pm
        }
      end

      raw = store.recent(limit: 500).reverse.find { |m| m[:id].to_s == @mid }
      return nil unless raw

      created = parse_at(raw[:at])
      { sender: raw[:sender], created_at: created, deleted: false, persistent: nil }
    end

    def apply!(conversation, body)
      ActiveRecord::Base.transaction do
        if conversation.persistent?
          pm = PersistentMessage.find_by(mid: @mid, conversation_id: conversation.id)
          pm.body = body
          pm.edited_at = Time.current
          pm.save!
        end

        edits_key = Messages::EditOverlay.edits_key(@conversation_id)
        client.hset(edits_key, @mid, body)
        client.expire(edits_key, Messages::Store::ACTIVE_TTL.to_i)
      end
    end

    def too_old?(created_at)
      return true if created_at.blank?

      Time.current - created_at > EDIT_WINDOW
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
