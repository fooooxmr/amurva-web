# frozen_string_literal: true

module Admin
  class FeedbacksController < BaseController
    def index
      scope = params[:filter] == "resolved" ? Feedback.resolved : Feedback.pending
      scope = scope.where(kind: params[:kind]) if Feedback::KINDS.include?(params[:kind])

      @feedbacks = scope.limit(200)
      @filter = params[:filter] == "resolved" ? "resolved" : "pending"
      @kind = params[:kind]
      @counts = {
        pending: Feedback.pending.count,
        resolved: Feedback.resolved.count
      }
    end

    def show
      @feedback = Feedback.find(params[:id])
      @author = User.find_by(anon_id: @feedback.author_anon_id) if @feedback.author_anon_id.present?
    end

    def update
      @feedback = Feedback.find(params[:id])

      case params[:action_kind]
      when "resolve"
        @feedback.mark_resolved!(admin_user: current_admin_user, note: params[:admin_note])
        redirect_to admin_feedbacks_path, notice: I18n.t("admin.feedbacks.flash.resolved")
      when "dismiss"
        @feedback.mark_resolved!(admin_user: current_admin_user,
                                 note: params[:admin_note],
                                 status: "dismissed")
        redirect_to admin_feedbacks_path, notice: I18n.t("admin.feedbacks.flash.dismissed")
      when "reopen"
        @feedback.update!(resolved_at: nil, resolved_by_admin_id: nil, status: "open")
        redirect_to admin_feedback_path(@feedback), notice: I18n.t("admin.feedbacks.flash.reopened")
      when "reply"
        # Reply без resolve — статус явный (in_progress|resolved|dismissed|open).
        # Пустой reply не пропускаем — иначе нечего показать юзеру.
        body = params[:admin_reply].to_s.strip
        if body.empty?
          redirect_to admin_feedback_path(@feedback),
                      alert: I18n.t("admin.feedbacks.flash.empty_reply")
          return
        end
        @feedback.reply_from_admin!(admin_user: current_admin_user,
                                    body: body,
                                    new_status: params[:status])
        redirect_to admin_feedback_path(@feedback),
                    notice: I18n.t("admin.feedbacks.flash.replied")
      when "status"
        new_status = params[:status]
        if Feedback::STATUSES.include?(new_status)
          @feedback.update!(status: new_status)
          redirect_to admin_feedback_path(@feedback),
                      notice: I18n.t("admin.feedbacks.flash.status_changed")
        else
          redirect_to admin_feedback_path(@feedback),
                      alert: I18n.t("admin.feedbacks.flash.unknown_action")
        end
      else
        redirect_to admin_feedbacks_path, alert: I18n.t("admin.feedbacks.flash.unknown_action")
      end
    end
  end
end
