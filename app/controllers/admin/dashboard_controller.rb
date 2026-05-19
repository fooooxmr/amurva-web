# frozen_string_literal: true

module Admin
  class DashboardController < BaseController
    def show
      # Базовые метрики ускоряем простыми COUNT'ами; на масштабе
      # десятков-сотен тысяч users они отрабатывают <50ms без
      # отдельной materialized view.
      @pending_reports = Report.where(status: "pending").count
      @critical_reports = Report.where(status: "pending", reason: "underage_self_report").count
      @dau = User.where("last_seen_at >= ?", 24.hours.ago).count
      @new_users_today = User.where("created_at >= ?", 24.hours.ago).count
      @total_users = User.count
      @banned_users = User.where("banned_until > ?", Time.current).count
      @active_conversations = Conversation.where(ended_at: nil).count
      @persistent_chats = Conversation.where(persistent: true).count
      @pending_feedbacks = Feedback.where(status: "pending").count if defined?(Feedback)

      # IP-баны: размер Redis-сета. Может быть медленно при огромном
      # ban-листе, но мы рассчитываем на сотни — не миллионы.
      @ip_bans_count = begin
        Rails.application.config.redis.scard(Admin::ApplyModeration::IP_BAN_REDIS_KEY).to_i
      rescue StandardError
        0
      end

      # Гистограмма репортов по reason (за 24ч) — помогает увидеть
      # вспышки spam-волн или скоординированных атак.
      @reports_by_reason_24h = Report.where("created_at >= ?", 24.hours.ago)
                                     .group(:reason)
                                     .count
    end
  end
end
