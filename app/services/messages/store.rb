# frozen_string_literal: true

module Messages
  class Store
    TTL = 1.hour
    # Активная сессия (открытый чат) продлевает TTL до 24 ч, чтобы reload
    # страницы или короткий уход с устройства не уносили историю.
    # См. `docs/08-security-privacy.md` § Data lifecycle.
    ACTIVE_TTL = 24.hours
    KEY_PREFIX = "conv"

    def initialize(conversation_id, redis: nil)
      @conv_id = conversation_id.to_s
      @key = "#{KEY_PREFIX}:#{conversation_id}:messages"
      @redis = redis
    end

    attr_reader :conv_id

    # `true` если ни одного edit/delete ещё не было — можем
    # пропустить overlay-чтения, чтобы не тратить лишние ROUND-TRIP'ы
    # на типичный «нечего перекрывать» путь. Это маленький cache hint;
    # реальный «hot path» — `Messages::Edit#apply!` пишет в эти ключи.
    def skip_overlay?
      edits_empty = !client.exists(Messages::EditOverlay.edits_key(@conv_id)).positive?
      all_empty   = !client.exists(Messages::EditOverlay.deletions_all_key(@conv_id)).positive?
      edits_empty && all_empty
    end

    # Принимает опциональный `mid` (ULID), чтобы вызывающая сторона
    # (Messages::Send) могла связать broadcast / DB-mirror одним и тем
    # же id'ом. Если не передан — генерим сами, но почти всегда он
    # уже сгенерирован выше (для echo в WebSocket-payload).
    def append(sender_anon_id:, body:, mid: nil, reply_to: nil)
      mid ||= ULID.generate
      data = {
        id: mid,
        sender: sender_anon_id,
        body: body,
        at: Time.current.iso8601
      }
      data[:reply_to] = reply_to if reply_to
      client.rpush(@key, data.to_json)
      client.expire(@key, TTL.to_i)
      mid
    end

    # Возвращает сообщения с применёнными overlay'ами edit/delete
    # (Redis-only слой). Для PG-фундаментальные эффекты применяются
    # в PersistentMessage.body / .deleted_at / .hidden_for.
    #
    # Если `viewer_anon_id` не задан, «удаление для себя» не учитывается
    # (например, при модерации / serv-у-сервиса чтениях).
    def recent(limit: 50, viewer_anon_id: nil)
      raw = client.lrange(@key, -limit, -1).map { |item| JSON.parse(item, symbolize_names: true) }
      return raw if viewer_anon_id.nil? && skip_overlay?

      Messages::EditOverlay.apply!(
        raw,
        conversation_id: conv_id,
        anon_id: viewer_anon_id.to_s,
        redis: client
      )
    rescue JSON::ParserError
      []
    end

    # Продлевает TTL до ACTIVE_TTL — вызываем, когда участник открывает чат,
    # чтобы не потерять историю при reload в течение суток.
    def touch!
      return unless key_exists?

      client.expire(@key, ACTIVE_TTL.to_i)
    end

    private

    def key_exists?
      result = client.exists(@key)
      result.is_a?(Integer) ? result.positive? : !!result
    end

    def client
      @redis || Rails.application.config.redis
    end
  end
end
