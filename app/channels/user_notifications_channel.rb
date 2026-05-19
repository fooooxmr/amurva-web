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
  end
end
