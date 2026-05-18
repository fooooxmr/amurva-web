# frozen_string_literal: true

class MatchingController < ApplicationController
  before_action :require_onboarded!
  before_action :require_not_banned!

  def show
    if (paired = active_conversation_for_current_user)
      redirect_to conversation_path(paired)
      return
    end

    @mood = current_user.mood
    @searching = flash[:matching_enqueued].present?
    @page_title = t("matching.title")
  end

  def create
    Matching::Enqueue.new(mood: current_user.mood, user_id: current_user.anon_id).call
    Matching::TryPairJob.perform_later(current_user.mood)
    redirect_to matching_path, flash: { matching_enqueued: true }
  end

  private

  def require_onboarded!
    return if current_user&.age_confirmed? && current_user.mood.present?

    redirect_to age_onboarding_path, alert: t("onboarding.errors.complete_first")
  end

  def require_not_banned!
    return unless current_user&.banned?

    redirect_to root_path, alert: t("matching.errors.banned")
  end

  # Resolves the «paired» race: if `Matching::TryPair` finished and
  # broadcast `paired` to `matching:<anon_id>` BEFORE this peer subscribed
  # via ActionCable, the user would otherwise stay on /matching forever.
  # On every render we look for an open conversation that already names
  # us as a peer and redirect there. See issue #9.
  def active_conversation_for_current_user
    return nil unless current_user

    Conversation
      .active_for(current_user.anon_id)
      .order(created_at: :desc)
      .first
  end
end
