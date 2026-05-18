# frozen_string_literal: true

module Messages
  class Store
    TTL = 1.hour
    KEY_PREFIX = "conv"

    def initialize(conversation_id)
      @key = "#{KEY_PREFIX}:#{conversation_id}:messages"
      @redis = Rails.application.config.redis
    end

    def append(sender_anon_id:, body:)
      payload = { sender: sender_anon_id, body: body, at: Time.current.iso8601 }.to_json
      @redis.rpush(@key, payload)
      @redis.expire(@key, TTL.to_i)
    end

    def recent(limit: 50)
      @redis.lrange(@key, -limit, -1).map { |raw| JSON.parse(raw, symbolize_names: true) }
    rescue JSON::ParserError
      []
    end
  end
end
