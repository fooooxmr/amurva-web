# frozen_string_literal: true

module Matching
  # Pairs the two oldest eligible users in the queue, creates a Conversation, sets cooldown keys.
  class TryPair
    COOLDOWN_SECONDS = 60

    def initialize(mood:, redis: nil)
      @mood = mood.to_s
      @redis = redis
    end

    # @return [Conversation, nil] the new conversation, or nil if no pair was formed
    def call
      pair = next_pair
      return if pair.blank?

      a_id, b_id = pair
      peer_a, peer_b = [ a_id, b_id ].minmax

      client.zrem(key, [ a_id, b_id ])

      conversation = Conversation.create!(
        peer_a_anon_id: peer_a,
        peer_b_anon_id: peer_b,
        mood: @mood,
        started_at: Time.current
      )

      set_cooldown(a_id)
      set_cooldown(b_id)

      broadcast_paired!(a_id, b_id, conversation)

      conversation
    end

    private

    def next_pair
      ids = client.zrange(key, 0, -1)
      chosen = []
      ids.each do |uid|
        next if on_cooldown?(uid)
        next if chosen.one? && blocked_pair?(chosen.first, uid)

        chosen << uid
        break if chosen.size == 2
      end
      return nil if chosen.size < 2

      chosen
    end

    def broadcast_paired!(a_id, b_id, conversation)
      payload = { event: "paired", conversation_id: conversation.id }
      ActionCable.server.broadcast(stream_name(a_id), payload)
      ActionCable.server.broadcast(stream_name(b_id), payload)
    end

    def stream_name(anon_id)
      "matching:#{anon_id}"
    end

    def on_cooldown?(anon_id)
      client.exists?(cooldown_key(anon_id))
    end

    def blocked_pair?(a_id, b_id)
      Users::BlockPeer.blocked?(a_id, b_id, redis: client) ||
        Users::BlockPeer.blocked?(b_id, a_id, redis: client)
    end

    def set_cooldown(anon_id)
      client.setex(cooldown_key(anon_id), COOLDOWN_SECONDS, "1")
    end

    def cooldown_key(anon_id)
      "match:cooldown:#{anon_id}"
    end

    def client
      @redis || Rails.application.config.redis
    end

    def key
      "match:#{@mood}:ru"
    end
  end
end
