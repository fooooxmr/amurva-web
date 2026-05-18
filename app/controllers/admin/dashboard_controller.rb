# frozen_string_literal: true

module Admin
  class DashboardController < BaseController
    def show
      @pending_reports = Report.where(status: "pending").count
      @dau = User.where("created_at >= ?", 24.hours.ago).count
      @total_users = User.count
    end
  end
end
