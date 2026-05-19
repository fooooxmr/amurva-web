# frozen_string_literal: true

module Admin
  class ReportsController < BaseController
    before_action :set_report, only: %i[show update]

    def index
      # Underage-репорты — самые срочные: критическое нарушение
      # возрастной политики 18+. Сортируем сначала по `critical = 1`,
      # потом по pending, потом по дате. Так модератор сразу видит
      # их в самом верху, даже если они старше других pending.
      @reports = Report.order(
        Arel.sql("CASE reason WHEN 'underage_self_report' THEN 0 ELSE 1 END"),
        Arel.sql("CASE status WHEN 'pending' THEN 0 ELSE 1 END"),
        created_at: :desc
      )
      @critical_count = Report.underage.pending.count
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
