# frozen_string_literal: true

class HomeController < ApplicationController
  def index
    @page_title = t("home.title")
    @active_conversations = active_conversations_for_current_user
    @active_conversation = @active_conversations.first
  end

  private

  # Возвращает активные эфемерные чаты пользователя. Persistent после
  # mutual-favorite promote закрываются (`ended_at` + `end_reason =
  # "promoted"`) и переезжают в /favorites — на главной они больше не
  # маячат, чтобы не мешать новому поиску. См. spec/services/favorites/
  # promote_to_persistent_spec.rb и фидбэк владельца от 2026-05-19.
  def active_conversations_for_current_user
    return Conversation.none unless current_user&.age_confirmed?

    Conversation
      .active_for(current_user.anon_id)
      .order(created_at: :desc)
  end
end
