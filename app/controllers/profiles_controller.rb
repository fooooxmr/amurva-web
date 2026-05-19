# frozen_string_literal: true

class ProfilesController < ApplicationController
  before_action :require_onboarded!

  def edit
    @page_title = t("profile.edit.title")
  end

  def update
    outcome = Profile::Update.new(
      user: current_user,
      attrs: profile_params
    ).call

    if outcome.success?
      redirect_to edit_profile_path, notice: t("profile.flash.updated")
    else
      flash.now[:alert] = outcome.errors.join(", ")
      @page_title = t("profile.edit.title")
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def profile_params
    params.permit(:mood, :bio, interest_tags: [])
  end

  def require_onboarded!
    return if current_user&.age_confirmed? && current_user.mood.present?

    redirect_to age_onboarding_path, alert: t("onboarding.errors.complete_first")
  end
end
