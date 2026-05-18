# frozen_string_literal: true

module Qa
  # Test-only user state mutators. Lets QA flip the current user between
  # banned / clean states to verify banned-flow without admin moderation.
  class UsersController < BaseController
    BAN_DURATION = 1.minute

    def ban_self
      return redirect_back_no_user unless current_user

      current_user.update!(banned_until: Time.current + BAN_DURATION, abuse_score: 100)
      redirect_back fallback_location: root_path,
                    notice: "[QA] Self-ban на #{BAN_DURATION.inspect}. Перейдите на /matching чтобы увидеть редирект."
    end

    def unban_self
      return redirect_back_no_user unless current_user

      current_user.update!(banned_until: nil, abuse_score: 0)
      redirect_back fallback_location: root_path, notice: "[QA] Бан снят."
    end

    private

    def redirect_back_no_user
      redirect_back fallback_location: root_path, alert: "[QA] Нет текущего пользователя (пройдите онбординг)."
    end
  end
end
