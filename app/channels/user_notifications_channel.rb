# frozen_string_literal: true

# Per-user fan-out канал для системных событий вне контекста
# конкретного `ConversationChannel`. Используется фоновым
# `tab_notifications_controller` для подсветки browser-tab title,
# когда юзер на другой вкладке браузера, а в Amurva происходит
# что-то важное (новое сообщение в сохранённом чате, найденный
# match и т.д.). Стрим именован `user:<anon_id>:notifications`,
# писатели — `Messages::Send` для persistent-чатов и
# `Matching::TryPair` через `MatchingChannel`.
class UserNotificationsChannel < ApplicationCable::Channel
  def subscribed
    stream_from "user:#{current_user.anon_id}:notifications"
    # Подписка == пользователь жив, поэтому фиксируем presence на старте.
    handle_heartbeat
  end

  # Клиент шлёт heartbeat ~раз в 25 секунд через `perform("ping")`.
  # Это держит ключ `presence:user:<anon_id>` живым (TTL 45s) и при
  # transition offline→online фанит presence-событие peer'ам.
  def ping
    handle_heartbeat
  end

  private

  def handle_heartbeat
    return unless current_user

    status = Presence::Tracker.mark_online!(current_user.anon_id)
    Presence::Tracker.touch_last_seen!(current_user)

    Presence::Broadcaster.broadcast_status(current_user.anon_id, status: "online") if status == :transitioned
  end
end
