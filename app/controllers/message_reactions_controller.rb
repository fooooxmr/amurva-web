# frozen_string_literal: true

# Toggle реакции на сообщение в чате (E11).
# Принимает `mid` сообщения и `emoji`, делегирует в
# `Messages::ToggleReaction`, broadcast'ит обновлённый snapshot
# через `ConversationChannel` обоим участникам.
class MessageReactionsController < ApplicationController
  before_action :require_onboarded!
  before_action :set_conversation

  def create
    outcome = Messages::ToggleReaction.new(
      conversation: @conversation,
      mid: params[:mid].to_s,
      anon_id: current_user.anon_id,
      emoji: params[:emoji].to_s
    ).call

    if outcome.ok?
      ConversationChannel.broadcast_to(@conversation, {
        event: "reaction_updated",
        mid: params[:mid].to_s,
        reactions: outcome.state
      })
      head :ok
    else
      render json: { error: outcome.error.to_s }, status: :unprocessable_entity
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
end
