# frozen_string_literal: true

module Admin
  class ModerationsController < BaseController
    def create
      user = User.find_by!(anon_id: params[:anon_id])
      outcome = Admin::ApplyModeration.new(
        target_anon_id: user.anon_id,
        action: params.require(:moderation_action),
        reason: params[:reason].presence || "admin action",
        report: nil,
        admin_user: current_admin_user
      ).call

      if outcome.ok?
        redirect_to admin_user_path(user.anon_id), notice: t("admin.users.flash.moderated")
      else
        redirect_to admin_user_path(user.anon_id), alert: t("admin.users.flash.failed")
      end
    end
  end
end
