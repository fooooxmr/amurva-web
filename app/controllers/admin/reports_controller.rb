# frozen_string_literal: true

module Admin
  class ReportsController < BaseController
    before_action :set_report, only: %i[show update]

    def index
      @reports = Report.order(Arel.sql("CASE status WHEN 'pending' THEN 0 ELSE 1 END"), created_at: :desc)
    end

    def show
      @flagged_messages = @report.conversation.flagged_messages.order(:flagged_at)
      @target = User.find_by(anon_id: @report.target_anon_id)
    end

    def update
      outcome = Admin::ApplyModeration.new(
        target_anon_id: @report.target_anon_id,
        action: params.require(:moderation_action),
        reason: params[:reason].presence || "admin review",
        report: @report,
        admin_user: current_admin_user
      ).call

      if outcome.ok?
        redirect_to admin_report_path(@report), notice: t("admin.reports.flash.resolved")
      else
        redirect_to admin_report_path(@report), alert: t("admin.reports.flash.failed")
      end
    end

    private

    def set_report
      @report = Report.find(params[:id])
    end
  end
end
