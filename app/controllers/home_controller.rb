# frozen_string_literal: true

class HomeController < ApplicationController
  def index
    @page_title = t("home.title")
    @active_conversations = active_conversations_for_current_user
    @active_conversation = @active_conversations.first
  end

  private

  # Возвращает все активные `Conversation` пользователя по новизне.
  # При наличии mutual-favorite чатов их может быть несколько
  # (parallel matching, ADR-0013 / E5 v2). См. `docs/specs/20260519-e5-v2-deep-redesign.md`.
  def active_conversations_for_current_user
    return Conversation.none unless current_user&.age_confirmed?

    Conversation
      .active_for(current_user.anon_id)
      .order(created_at: :desc)
  end
end
