# frozen_string_literal: true

class HomeController < ApplicationController
  def index
    @page_title = t("home.title")
    @active_conversation = active_conversation_for_current_user
  end

  private

  # Лента активной беседы должна переживать перезагрузку:
  # если у текущего пользователя есть открытая `Conversation`,
  # лендинг показывает CTA «Продолжить». См. ADR-0013-proposed.
  def active_conversation_for_current_user
    return nil unless current_user&.age_confirmed?

    Conversation
      .active_for(current_user.anon_id)
      .order(created_at: :desc)
      .first
  end
end
