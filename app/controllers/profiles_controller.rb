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

    respond_to do |format|
      if outcome.success?
        # Turbo (auto-save с формы) — никакого редиректа: возвращаем
        # пустой turbo_stream-ответ. Stimulus-контроллер `auto-save`
        # ловит `turbo:submit-end` и сам показывает «сохранено».
        # Перерендеривать страницу нельзя — bio потеряет фокус,
        # mood-art переинициализируется.
        format.turbo_stream { head :no_content }
        format.html { redirect_to edit_profile_path, notice: t("profile.flash.updated") }
      else
        format.turbo_stream do
          # 422 заставит Turbo вызвать `submit-end` с success=false —
          # индикатор покажет ошибку.
          head :unprocessable_entity
        end
        format.html do
          flash.now[:alert] = outcome.errors.join(", ")
          @page_title = t("profile.edit.title")
          render :edit, status: :unprocessable_entity
        end
      end
    end
  end

  private

  def profile_params
    params.permit(:mood, :bio, interest_tags: [], preferred_languages: [])
  end

  def require_onboarded!
    return if current_user&.age_confirmed? && current_user.mood.present?

    redirect_to age_onboarding_path, alert: t("onboarding.errors.complete_first")
  end
end
