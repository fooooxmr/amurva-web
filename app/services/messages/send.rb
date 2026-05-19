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

    def initialize(conversation_id:, sender_anon_id:, body:, redis: nil, reply_to_mid: nil)
      @conversation_id = conversation_id.to_s
      @sender_anon_id = sender_anon_id.to_s
      @body = body.to_s
      @redis = redis
      @reply_to_mid = reply_to_mid.presence&.to_s
    end

    def call
      conversation = Conversation.find_by(id: @conversation_id)
      return self.class.failure(:conversation_not_found) unless conversation

      unless participant?(conversation)
        return self.class.failure(:forbidden)
      end

      # Persistent-чат после promote несёт `ended_at` как «архивный»
      # маркер, но писать в него по-прежнему можно — это и есть его
      # «второй жизненный цикл» из «Избранного». Блокируем отправку
      # только для эфемерных чатов с реальным завершением.
      if conversation.ended_at.present? && !conversation.persistent?
        return self.class.failure(:conversation_ended)
      end

      if sender_banned?
        return self.class.failure(:banned)
      end

      # Критический под-сценарий: пользователь сам объявил, что ему <18.
      # Это явное нарушение возрастной политики, и сообщение должно
      # быть остановлено до сохранения. Эскалируем в админ-инцидент
      # (создаём Report + temp-ban) и возвращаем :banned.
      if (underage = scan_underage(@body, conversation))
        return self.class.failure(underage)
      end

      reason = scan_sentinel(@body, conversation)
      return self.class.failure(reason) if reason

      reply_to_snapshot = build_reply_to_snapshot(conversation)

      # Один стабильный `mid` (ULID) на сообщение — он же будет в:
      #   1) Redis payload (Messages::Store)
      #   2) PersistentMessage.mid (если persistent)
      #   3) WebSocket-broadcast → DOM data-message-id
      # Это foundation для reactions/replies/edit/delete (E11).
      mid = ULID.generate
      store.append(
        sender_anon_id: @sender_anon_id,
        body: @body,
        mid: mid,
        reply_to: reply_to_snapshot
      )

      persistent_message = nil
      if conversation.persistent?
        persistent_message = Messages::PersistentStore.new(@conversation_id).append(
          sender_anon_id: @sender_anon_id,
          body: @body,
          mid: mid,
          expires_at: persistent_expiry(conversation),
          reply_to: reply_to_snapshot
        )
      end

      payload = {
        event: "message",
        conversation_id: @conversation_id,
        sender: @sender_anon_id,
        body: @body,
        at: (persistent_message&.created_at || Time.current).iso8601,
        persistent: conversation.persistent?,
        mid: mid
      }
      payload[:reply_to] = reply_to_snapshot if reply_to_snapshot
      # Сохраняем устаревший `:id` (UUID PersistentMessage) для backward-
      # совместимости с уже задеплоенными клиентами; новый клиент читает
      # `:mid`. Удалим `:id` в следующей итерации.
      payload[:id] = persistent_message.id if persistent_message
      ConversationChannel.broadcast_to(conversation, payload)

      # Persistent-чаты живут «в фоне» (в /favorites). Если peer
      # сейчас на другой вкладке Amurva или другой вкладке браузера,
      # `ConversationChannel` ему ничего не покажет (он не подписан).
      # Бросаем дополнительный fan-out в личный stream peer'а — его
      # ловит `tab_notifications_controller` для browser-tab title и
      # tabbar-бейджа.
      notify_peer_of_persistent_message(conversation) if conversation.persistent?

      run_anti_grooming(conversation, mid: mid)

      self.class.success(payload)
    end

    private

    def participant?(conversation)
      [ conversation.peer_a_anon_id, conversation.peer_b_anon_id ].include?(@sender_anon_id)
    end

    def sender_banned?
      user = User.find_by(anon_id: @sender_anon_id)
      user&.banned?
    end

    def store
      Messages::Store.new(@conversation_id, redis: @redis)
    end

    def notify_peer_of_persistent_message(conversation)
      peer_id = peer_anon_id_for(conversation, @sender_anon_id)
      return if peer_id.blank?

      ActionCable.server.broadcast(
        "user:#{peer_id}:notifications",
        {
          event: "persistent_unread",
          conversation_id: conversation.id,
          sender_anon_id: @sender_anon_id
        }
      )
    rescue StandardError => e
      Rails.logger.warn("notify_peer_of_persistent_message failed: #{e.message}")
    end

    def peer_anon_id_for(conversation, anon_id)
      conversation.peer_a_anon_id == anon_id ? conversation.peer_b_anon_id : conversation.peer_a_anon_id
    end

    # Преобразует `@reply_to_mid` в denormalized snapshot (mid + sender +
    # 120-симв. превью). Снимок намеренно не пере-fetch'ится при edit/
    # delete оригинала: показываем то, что было видно автору в момент
    # написания ответа. Сообщение, на которое мы реплаимся, ищем в:
    #   1) Redis (`Messages::Store.recent`),
    #   2) если persistent — `PersistentMessage.mid`.
    # Невалидный/чужой mid игнорим: лучше отправить ответ без quote,
    # чем фейлить сообщение целиком.
    def build_reply_to_snapshot(conversation)
      return nil if @reply_to_mid.blank?

      target = find_reply_target(conversation)
      return nil unless target

      {
        mid: target[:mid],
        sender: target[:sender],
        preview: target[:body].to_s.delete("\u0000")[0, 120]
      }
    end

    def find_reply_target(conversation)
      from_redis = store.recent(limit: 200).reverse.find { |m| m[:id].to_s == @reply_to_mid }
      if from_redis
        return { mid: from_redis[:id], sender: from_redis[:sender], body: from_redis[:body] }
      end

      if conversation.persistent?
        pm = PersistentMessage.find_by(mid: @reply_to_mid, conversation_id: conversation.id)
        return { mid: pm.mid, sender: pm.sender_anon_id, body: pm.body } if pm
      end

      nil
    end

    def persistent_expiry(conversation)
      seconds = conversation.self_destruct_seconds
      return nil unless seconds&.positive?

      seconds.seconds.from_now
    end

    # Под-сценарий «само-объявление возраста <18»: запускает
    # `HandleUnderageReport`, который создаёт системный Report
    # в админ-очередь и temp-ban'ит пользователя. Возвращает `:banned`
    # — то же самое, что и обычный sentinel-ban, чтобы UI на клиенте
    # реагировал одинаково (Сообщение не отправляется, доступ закрыт).
    def scan_underage(body, conversation)
      result = Moderation::UnderageDetector.scan(body)
      return nil unless result.detected?

      Moderation::HandleUnderageReport.new(
        sender_anon_id: @sender_anon_id,
        conversation: conversation,
        body: body,
        reasons: result.reasons
      ).call

      :banned
    end

    # @return [Symbol, nil] rejection reason or nil when allowed
    def scan_sentinel(body, conversation)
      stripped = body.strip
      return :blank if stripped.empty?
      return :too_long if stripped.bytesize > MAX_BODY_BYTES

      result = Moderation::MessageScanner.scan(stripped)

      if result.ban? || result.block?
        Moderation::Enforce.new(
          sender_anon_id: @sender_anon_id,
          conversation: conversation,
          body: stripped,
          reasons: result.reasons,
          decision: result.decision
        ).call
        return :banned if result.ban?

        return :blocked
      end

      nil
    end

    def run_anti_grooming(conversation, mid: nil)
      recent = store.recent(limit: Moderation::AntiGrooming::MESSAGE_WINDOW)
      result = Moderation::AntiGrooming.check(recent, sender_anon_id: @sender_anon_id)
      return unless result.flag?

      FlaggedMessage.create!(
        conversation_id: conversation.id,
        sender_anon_id: @sender_anon_id,
        body_ciphertext: Anonymity::MessageCipher.encrypt(@body),
        reason: result.reasons.join(","),
        flagged_at: Time.current
      )

      conversation.update!(flagged: true)
      Moderation::NotifyPeer.new(
        conversation: conversation,
        sender_anon_id: @sender_anon_id,
        reasons: result.reasons,
        mid: mid
      ).call
    end
  end
end
