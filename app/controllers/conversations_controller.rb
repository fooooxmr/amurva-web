# frozen_string_literal: true

class ConversationsController < ApplicationController
  before_action :require_onboarded!

  def show
    @conversation = Conversation.find(params[:id])
    head :forbidden unless participant?(@conversation)

    @self_anon_id = current_user.anon_id
    @messages = Messages::Store.new(@conversation.id).recent
  end

  private

  def require_onboarded!
    return if current_user&.age_confirmed?

    redirect_to age_onboarding_path
  end

  def participant?(conversation)
    [ conversation.peer_a_anon_id, conversation.peer_b_anon_id ].include?(current_user.anon_id)
  end
end
