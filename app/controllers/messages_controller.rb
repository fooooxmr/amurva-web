# frozen_string_literal: true

# E11.3: edit / delete конкретного сообщения, адресуемого через
# стабильный `mid` (см. PR #57). Resource живёт под conversation:
#
#   PATCH  /conversations/:conversation_id/messages/:mid
#   DELETE /conversations/:conversation_id/messages/:mid?scope=self|all
#
# Контроллер тонкий: вся проверка прав / окон / sentinel-скана —
# в `Messages::Edit` и `Messages::Delete`.
class MessagesController < ApplicationController
  before_action :require_onboarded!
  before_action :set_conversation

  def update
    outcome = Messages::Edit.new(
      conversation_id: @conversation.id,
      mid: params[:id].to_s,
      anon_id: current_user.anon_id,
      body: params[:body].to_s
    ).call

    if outcome.ok?
      head :ok
    else
      render json: { error: outcome.error.to_s }, status: error_status(outcome.error)
    end
  end

  def destroy
    outcome = Messages::Delete.new(
      conversation_id: @conversation.id,
      mid: params[:id].to_s,
      anon_id: current_user.anon_id,
      scope: params[:scope].presence || "self"
    ).call

    if outcome.ok?
      head :ok
    else
      render json: { error: outcome.error.to_s }, status: error_status(outcome.error)
    end
  end

  private

  def require_onboarded!
    return if current_user&.age_confirmed?

    head :forbidden
  end

  def set_conversation
    @conversation = Conversation.find(params[:conversation_id])
  end

  def error_status(error)
    case error
    when :forbidden then :forbidden
    when :not_found, :conversation_not_found then :not_found
    else :unprocessable_entity
    end
  end
end
