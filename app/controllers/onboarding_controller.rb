# frozen_string_literal: true

class OnboardingController < ApplicationController
  before_action :reload_current_user
  before_action :assign_page_title

  def age
    redirect_to mood_onboarding_path if current_user&.age_confirmed_at.present?
  end

  def confirm_age
    user = Onboarding::Complete.ensure_user!(anon_id, locale_hint: I18n.locale.to_s)
    result = Onboarding::Complete.confirm_age!(user: user, confirmed: ActiveModel::Type::Boolean.new.cast(params[:age_confirmed]))

    if result.success?
      redirect_to mood_onboarding_path, notice: t("onboarding.flash.age_saved")
    else
      flash.now[:alert] = result.errors.join(", ")
      render :age, status: :unprocessable_entity
    end
  end

  def mood
    unless current_user&.age_confirmed_at.present?
      redirect_to age_onboarding_path, alert: t("onboarding.flash.finish_age_first")
      return
    end

    redirect_to tags_onboarding_path if current_user.mood.present?
  end

  def select_mood
    unless current_user&.age_confirmed_at.present?
      redirect_to age_onboarding_path, alert: t("onboarding.flash.finish_age_first")
      return
    end

    mood = params[:mood].to_s
    unless User::MOODS.include?(mood)
      flash.now[:alert] = t("onboarding.errors.mood_invalid")
      render :mood, status: :unprocessable_entity
      return
    end

    result = Onboarding::Complete.set_mood!(
      user: current_user,
      mood: mood,
      preferred_languages: params[:preferred_languages]
    )
    if result.success?
      redirect_to tags_onboarding_path, notice: t("onboarding.flash.mood_saved")
    else
      flash.now[:alert] = result.errors.join(", ")
      render :mood, status: :unprocessable_entity
    end
  end

  def tags
    unless current_user&.age_confirmed_at.present?
      redirect_to age_onboarding_path, alert: t("onboarding.flash.finish_age_first")
      return
    end

    unless current_user.mood.present?
      redirect_to mood_onboarding_path, alert: t("onboarding.flash.pick_mood_first")
      nil
    end
  end

  def complete
    unless current_user&.age_confirmed_at.present?
      redirect_to age_onboarding_path, alert: t("onboarding.flash.finish_age_first")
      return
    end

    unless current_user.mood.present?
      redirect_to mood_onboarding_path, alert: t("onboarding.flash.pick_mood_first")
      return
    end

    tags = params[:interest_tags] || []
    result = Onboarding::Complete.finalize!(user: current_user, interest_tags: tags, bio: params[:bio])

    if result.success?
      redirect_to root_path, notice: t("onboarding.flash.done", nickname: current_user.nickname)
    else
      flash.now[:alert] = result.errors.join(", ")
      render :tags, status: :unprocessable_entity
    end
  end

  private

  def assign_page_title
    @page_title = case action_name
    when "age", "confirm_age" then t("onboarding.age.title")
    when "mood", "select_mood" then t("onboarding.mood.title")
    when "tags", "complete" then t("onboarding.tags.title")
    else t("onboarding.title")
    end
  end

  def reload_current_user
    @current_user = User.find_by(anon_id: anon_id)
  end
end
