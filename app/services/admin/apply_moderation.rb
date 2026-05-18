# frozen_string_literal: true

module Admin
  class ApplyModeration
    ACTIONS = %w[warn mute ban dismiss].freeze
    MUTE_HOURS = 24

    Result = Struct.new(:ok?, :error, keyword_init: true)

    def self.success
      Result.new(ok?: true, error: nil)
    end

    def self.failure(error)
      Result.new(ok?: false, error: error)
    end

    def initialize(target_anon_id:, action:, reason:, report: nil, admin_user:)
      @target_anon_id = target_anon_id.to_s
      @action = action.to_s
      @reason = reason.to_s
      @report = report
      @admin_user = admin_user
    end

    def call
      return self.class.failure(:invalid_action) unless ACTIONS.include?(@action)

      user = User.find_by(anon_id: @target_anon_id)
      return self.class.failure(:user_not_found) unless user

      ActiveRecord::Base.transaction do
        apply_to_user!(user)
        log_action!
        resolve_report! if @report
      end

      self.class.success
    end

    private

    def apply_to_user!(user)
      case @action
      when "warn"
        user.update!(abuse_score: user.abuse_score + 5)
      when "mute"
        user.update!(banned_until: MUTE_HOURS.hours.from_now)
      when "ban"
        user.update!(banned_until: 10.years.from_now, abuse_score: user.abuse_score + 50)
      when "dismiss"
        # no user field changes
      end
    end

    def log_action!
      ModerationAction.create!(
        target_anon_id: @target_anon_id,
        actor_type: "admin",
        action: @action,
        reason: @reason,
        metadata: { admin_user_id: @admin_user.id, report_id: @report&.id }
      )
    end

    def resolve_report!
      @report.update!(
        status: @action == "dismiss" ? "dismissed" : "action_taken",
        action_taken: @action,
        reviewed_at: Time.current
      )
    end
  end
end
