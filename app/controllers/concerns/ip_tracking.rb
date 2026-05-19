# frozen_string_literal: true

# Concern для трекинга IP-хеша пользователей + проверки IP-бана.
#
# Логика:
# 1. На каждый аутентифицированный request вычисляем HMAC-SHA256 от
#    `request.remote_ip` (с server-side секретом). Это opaque-хеш,
#    который admin не может обратить в plain-IP.
# 2. Если хеш есть в Redis-сете `block:ip_hash:{hash}` — render 403
#    и логируем попытку обхода.
# 3. Иначе обновляем `last_ip_hash` пользователя (rate-limited:
#    не чаще раза в N минут, чтобы не дёргать DB).
#
# Подключается в `ApplicationController` после `current_user` (или в
# контроллерах, где `current_user` доступен).
module IpTracking
  extend ActiveSupport::Concern

  IP_HASH_REFRESH_INTERVAL = 5.minutes
  IP_BAN_REDIS_KEY = "block:ip_hash"

  included do
    before_action :enforce_ip_ban!, :track_ip_hash
  end

  private

  def ip_hash_for(ip)
    secret = Rails.application.secret_key_base
    OpenSSL::HMAC.hexdigest("SHA256", secret, ip.to_s)
  end

  def enforce_ip_ban!
    ip = request.remote_ip
    return if ip.blank?

    redis = Rails.application.config.redis
    return unless redis.sismember(IP_BAN_REDIS_KEY, ip_hash_for(ip))

    Rails.logger.warn("[IpTracking] blocked request from banned IP-hash")
    render plain: I18n.t("admin.ip_ban.access_denied",
                          default: "Access denied"), status: :forbidden
  rescue StandardError => e
    # Redis недоступен — не блокируем легитимных пользователей.
    Rails.logger.warn("[IpTracking] redis check failed: #{e.message}")
  end

  def track_ip_hash
    return unless respond_to?(:current_user, true) && current_user
    return if request.remote_ip.blank?

    last = current_user.last_seen_at
    return if last && last > IP_HASH_REFRESH_INTERVAL.ago && current_user.last_ip_hash.present?

    new_hash = ip_hash_for(request.remote_ip)
    current_user.update_columns(
      last_ip_hash: new_hash,
      last_seen_at: Time.current
    )
  rescue StandardError => e
    Rails.logger.warn("[IpTracking] track failed: #{e.message}")
  end
end
