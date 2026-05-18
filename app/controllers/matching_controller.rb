# frozen_string_literal: true

class MatchingController < ApplicationController
  before_action :require_onboarded!

  def show
    @mood = current_user.mood
  end

  def create
    if current_user.banned?
      redirect_to root_path, alert: t("matching.errors.banned")
      return
    end

    Matching::Enqueue.new(mood: current_user.mood, user_id: current_user.anon_id).call
    Matching::TryPairJob.perform_later(current_user.mood)
    redirect_to matching_path, notice: t("matching.enqueued")
  end

  private

  def require_onboarded!
    return if current_user&.age_confirmed? && current_user.mood.present?

    redirect_to age_onboarding_path, alert: t("onboarding.errors.complete_first")
  end
end
