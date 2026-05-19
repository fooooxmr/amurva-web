# frozen_string_literal: true

module Presence
  # Service-обёртка вокруг Redis ключа `presence:user:<anon_id>`
  # с TTL ~45 секунд. Клиент шлёт heartbeat каждые ~25s через
  # `UserNotificationsChannel`, мы продлеваем TTL. Если за 45s
  # ни одного ping'а — ключ умирает, юзер считается оффлайн.
  #
  # `mark_online!` возвращает `:transitioned` если до этого
  # пользователя в индексе не было (offline→online) и `:refreshed`,
  # если только обновляем TTL. Зачем — broadcast peer'ам делается
  # только при transition, чтобы не давить шину каждым heartbeat'ом.
  #
  # `touch_last_seen!` пишет `last_seen_at` в Postgres throttled
  # (не чаще, чем раз в минуту), чтобы при потере online-статуса
  # на чужой странице peer мог видеть «был N минут назад».
  class Tracker
    TTL_SECONDS = 45
    LAST_SEEN_THROTTLE = 60 # seconds — минимальный интервал между UPDATE
    KEY_PREFIX = "presence:user:"
    LAST_SEEN_THROTTLE_PREFIX = "presence:last_seen_throttle:"

    class << self
      def mark_online!(anon_id, redis: nil)
        return :noop if anon_id.blank?

        r = redis || default_redis
        key = key_for(anon_id)
        # SET ... NX EX 45 — если ключа не было, ставим; иначе nil.
        was_absent = r.set(key, "1", nx: true, ex: TTL_SECONDS)
        if was_absent
          :transitioned
        else
          r.expire(key, TTL_SECONDS)
          :refreshed
        end
      end

      def mark_offline!(anon_id, redis: nil)
        return if anon_id.blank?

        r = redis || default_redis
        r.del(key_for(anon_id))
      end

      def online?(anon_id, redis: nil)
        return false if anon_id.blank?

        r = redis || default_redis
        # `EXISTS` returns Integer для боевого redis-rb и Boolean
        # для MockRedis — нормализуем.
        result = r.exists(key_for(anon_id))
        result.is_a?(Integer) ? result.positive? : !!result
      end

      def touch_last_seen!(user, redis: nil, now: Time.current)
        return unless user

        r = redis || default_redis
        throttle_key = "#{LAST_SEEN_THROTTLE_PREFIX}#{user.anon_id}"
        # SETNX-эквивалент с EX: если кто-то уже коснулся
        # `last_seen_at` за последнюю минуту, ничего не делаем,
        # чтобы не дёргать Postgres от каждого heartbeat'а.
        return unless r.set(throttle_key, "1", nx: true, ex: LAST_SEEN_THROTTLE)

        user.update_columns(last_seen_at: now)
      end

      private

      def key_for(anon_id) = "#{KEY_PREFIX}#{anon_id}"

      def default_redis = Rails.application.config.redis
    end
  end
end
