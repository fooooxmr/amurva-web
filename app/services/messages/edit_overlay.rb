# frozen_string_literal: true

module Messages
  # Тонкая обвязка над Redis для edit/delete-оверлеев, применяемых при
  # чтении эфемерных сообщений. Держит логику ключей в одном месте,
  # чтобы Store / Edit / Delete не дублировали строки.
  #
  # Ключи:
  #   conv:<id>:edits           Hash{mid => new_body}
  #   conv:<id>:deletions:all   Set<mid>
  #   conv:<id>:deletions:self:<anon_id>  Set<mid>
  module EditOverlay
    module_function

    def edits_key(conversation_id)
      "conv:#{conversation_id}:edits"
    end

    def deletions_all_key(conversation_id)
      "conv:#{conversation_id}:deletions:all"
    end

    def deletions_self_key(conversation_id, anon_id)
      "conv:#{conversation_id}:deletions:self:#{anon_id}"
    end

    def apply!(messages, conversation_id:, anon_id:, redis: nil)
      client = redis || Rails.application.config.redis
      edits  = client.hgetall(edits_key(conversation_id)) || {}
      deleted_all  = Array(client.smembers(deletions_all_key(conversation_id)))
      deleted_self = Array(client.smembers(deletions_self_key(conversation_id, anon_id)))

      messages.filter_map do |msg|
        next if deleted_self.include?(msg[:id])

        msg = msg.dup
        if deleted_all.include?(msg[:id])
          msg[:body] = ""
          msg[:deleted] = true
        end

        if (new_body = edits[msg[:id]])
          msg[:body] = new_body
          msg[:edited] = true
        end

        msg
      end
    end
  end
end
