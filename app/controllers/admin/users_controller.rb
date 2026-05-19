# frozen_string_literal: true

module Admin
  class UsersController < BaseController
    def index
      @q = params[:q].to_s.strip
      @filter = params[:filter].to_s

      scope = User.all
      scope =
        case @filter
        when "banned"
          scope.where("banned_until > ?", Time.current)
        when "abusive"
          # Топ "проблемных" — high abuse_score, могут быть невидимыми
          # для ban'а ещё, но достойны внимания.
          scope.where("abuse_score >= ?", 25)
        when "recent"
          scope.where("last_seen_at >= ?", 24.hours.ago)
        else
          scope
        end

      if @q.present?
        if @q.match?(User::ULID_FORMAT)
          scope = scope.where(anon_id: @q)
        else
          escaped = @q.gsub("\\", "\\\\").gsub("%", "\\%").gsub("_", "\\_")
          scope = scope.where("nickname ILIKE ?", "%#{escaped}%")
        end
      end

      @users = scope.order(created_at: :desc).limit(50)
    end

    def show
      @user = User.find_by!(anon_id: params[:anon_id])
      @moderation_actions = ModerationAction.where(target_anon_id: @user.anon_id).order(created_at: :desc).limit(20)
      @reports_against = Report.where(target_anon_id: @user.anon_id).order(created_at: :desc).limit(10)
    end
  end
end
