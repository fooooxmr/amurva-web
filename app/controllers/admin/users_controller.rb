# frozen_string_literal: true

module Admin
  class UsersController < BaseController
    def index
      @q = params[:q].to_s.strip
      @users =
        if @q.present?
          if @q.match?(User::ULID_FORMAT)
            User.where(anon_id: @q)
          else
            escaped = @q.gsub("\\", "\\\\").gsub("%", "\\%").gsub("_", "\\_")
            User.where("nickname ILIKE ?", "%#{escaped}%")
          end
        else
          User.order(created_at: :desc).limit(50)
        end
    end

    def show
      @user = User.find_by!(anon_id: params[:anon_id])
      @moderation_actions = ModerationAction.where(target_anon_id: @user.anon_id).order(created_at: :desc).limit(20)
      @reports_against = Report.where(target_anon_id: @user.anon_id).order(created_at: :desc).limit(10)
    end
  end
end
