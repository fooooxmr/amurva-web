# frozen_string_literal: true

class ContentReportsController < ApplicationController
  # Reporting must not require an anon_id — anyone can report illegal
  # content (DSA Art. 16). We still drop a cookie *after* successful
  # submission so the report shows up in the user's notifications.
  skip_before_action :ensure_anon_id_cookie, only: %i[new create]

  def new
    @content_report = ContentReport.new
  end

  def create
    @content_report = ContentReport.new(report_params)
    @content_report.reporter_ip_hash = hashed_ip
    @content_report.reporter_country = request.headers["CF-IPCountry"].presence || "XX"

    if @content_report.save
      LegalMailer.with(report: @content_report).report_received.deliver_later
      redirect_to content_report_path(@content_report),
                  notice: I18n.t("content_reports.create.acknowledged")
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
    @content_report = ContentReport.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    raise ActionController::RoutingError, "unknown report"
  end

  private

  def report_params
    params.require(:content_report).permit(
      :category, :description, :target_locator, :incident_at,
      :good_faith, :contact_email
    )
  end

  def hashed_ip
    salt = Rails.application.credentials.dig(:reports, :ip_salt) ||
           ENV.fetch("REPORT_IP_SALT", "dev-salt-do-not-use-in-prod")
    Digest::SHA256.hexdigest("#{request.remote_ip}:#{salt}:#{Date.today.iso8601}")
  end
end
