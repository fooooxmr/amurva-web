# frozen_string_literal: true

# Принимает опциональный rating о собеседнике после завершённого чата.
# Идемпотентен: попытка переотправить rating за тот же чат не падает,
# а просто молча игнорируется (мы выдаём 200, не зависая на дублях).
class PeerRatingsController < ApplicationController
  before_action :require_onboarded!
  before_action :set_conversation

  def new
    @peer_anon_id = peer_anon_id_for(@conversation)
    head :forbidden and return if @peer_anon_id.blank?

    @existing = PeerRating.find_by(
      rater_anon_id: current_user.anon_id,
      target_anon_id: @peer_anon_id,
      conversation_id: @conversation.id
    )
  end

  def create
    peer_id = peer_anon_id_for(@conversation)
    head :forbidden and return if peer_id.blank?

    # Идемпотентно: дубликат по (rater, target, conversation) ловим как
    # «спасибо, уже учли». В UI это означает, что юзер случайно нажал
    # «отправить» дважды — это не должно ронять страницу.
    begin
      PeerRating.create(
        rater_anon_id: current_user.anon_id,
        target_anon_id: peer_id,
        conversation_id: @conversation.id,
        sentiment: params[:sentiment].to_s,
        tags: Array(params[:tags]).map(&:to_s) & PeerRating::TAGS
      )
    rescue ActiveRecord::RecordNotUnique
      # уже есть — silently noop
    end

    redirect_to root_path, notice: t("peer_ratings.flash.thanks")
  end

  private

  def require_onboarded!
    return if current_user&.age_confirmed?

    redirect_to age_onboarding_path
  end

  def set_conversation
    @conversation = Conversation.find_by(id: params[:conversation_id])
    head :not_found and return if @conversation.nil?
  end

  def peer_anon_id_for(conv)
    me = current_user.anon_id
    return conv.peer_b_anon_id if conv.peer_a_anon_id == me
    return conv.peer_a_anon_id if conv.peer_b_anon_id == me

    nil
  end
end
