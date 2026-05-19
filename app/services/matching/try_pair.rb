# frozen_string_literal: true

module Matching
  # Pairs the two oldest eligible users in a (mood, lang) queue, creates
  # a Conversation, sets cooldown keys. Кандидаты должны иметь
  # пересечение `preferred_languages` — иначе один скипается. После
  # успешной пары обоих юзеров снимаем со ВСЕХ их языковых очередей,
  # чтобы они не «висели» где-то ещё.
  class TryPair
    COOLDOWN_SECONDS = 60

    def initialize(mood:, lang: "ru", redis: nil)
      @mood = mood.to_s
      @lang = lang.to_s
      @redis = redis
    end

    # @return [Conversation, nil] the new conversation, or nil if no pair was formed
    def call
      pair = next_pair
      return if pair.blank?

      a_id, b_id = pair
      peer_a, peer_b = [ a_id, b_id ].minmax

      # Снимаем ВЕЗДЕ (по всем языкам), а не только в текущей `:lang`-
      # очереди, иначе спаренные могут остаться доступными в других
      # языковых очередях и быть подобраны ещё раз.
      dequeue_everywhere(a_id)
      dequeue_everywhere(b_id)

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

    # Подбираем двух с пересечением языков. Идём по очереди от старейшего
    # к новому; первого подходящего фиксируем, второго — фильтруем по
    # пересечению `preferred_languages` и блок-листам.
    def next_pair
      ids = client.zrange(key, 0, -1)
      candidates = User.where(anon_id: ids).index_by(&:anon_id)

      first = nil
      ids.each do |uid|
        next if on_cooldown?(uid)
        next unless candidates[uid]

        if first.nil?
          first = candidates[uid]
          next
        end

        next if blocked_pair?(first.anon_id, uid)
        next unless share_language?(first, candidates[uid])

        return [ first.anon_id, uid ]
      end

      nil
    end

    def share_language?(user_a, user_b)
      (user_a.effective_languages & user_b.effective_languages).any?
    end

    def dequeue_everywhere(anon_id)
      User::LANGUAGES.each do |lang|
        client.zrem("match:#{@mood}:#{lang}", anon_id)
      end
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
      "match:#{@mood}:#{@lang}"
    end
  end
end
