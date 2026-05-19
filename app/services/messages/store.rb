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
      @key = "#{KEY_PREFIX}:#{conversation_id}:messages"
      @redis = redis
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

    def recent(limit: 50)
      client.lrange(@key, -limit, -1).map { |raw| JSON.parse(raw, symbolize_names: true) }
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
