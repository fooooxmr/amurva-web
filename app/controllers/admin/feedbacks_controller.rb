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

      if params[:action_kind] == "resolve"
        @feedback.mark_resolved!(admin_user: current_admin_user, note: params[:admin_note])
        redirect_to admin_feedbacks_path, notice: I18n.t("admin.feedbacks.flash.resolved")
      elsif params[:action_kind] == "reopen"
        @feedback.update!(resolved_at: nil, resolved_by_admin_id: nil)
        redirect_to admin_feedback_path(@feedback), notice: I18n.t("admin.feedbacks.flash.reopened")
      else
        redirect_to admin_feedbacks_path, alert: I18n.t("admin.feedbacks.flash.unknown_action")
      end
    end
  end
end
