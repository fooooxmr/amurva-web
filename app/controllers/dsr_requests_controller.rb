# frozen_string_literal: true

class DsrRequestsController < ApplicationController
  skip_before_action :ensure_anon_id_cookie, only: %i[new create show]

  def new
    @dsr_request = DsrRequest.new(anon_id: anon_id_hint)
  end

  def create
    @dsr_request = DsrRequest.new(dsr_params)
    @dsr_request.requester_ip_hash = hashed_ip
    @dsr_request.requester_country = request.headers["CF-IPCountry"].presence || "XX"

    if @dsr_request.save
      LegalMailer.with(dsr: @dsr_request).dsr_received.deliver_later
      redirect_to dsr_request_path(@dsr_request),
                  notice: I18n.t("dsr_requests.create.acknowledged")
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
    @dsr_request = DsrRequest.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    raise ActionController::RoutingError, "unknown DSR"
  end

  private

  def dsr_params
    params.require(:dsr_request).permit(
      :request_type, :jurisdiction, :anon_id, :description, :contact_email
    )
  end

  def anon_id_hint
    cookies.signed[ApplicationController::ANON_ID_COOKIE]
  end

  def hashed_ip
    salt = Rails.application.credentials.dig(:reports, :ip_salt) ||
           ENV.fetch("REPORT_IP_SALT", "dev-salt-do-not-use-in-prod")
    Digest::SHA256.hexdigest("#{request.remote_ip}:#{salt}:#{Date.today.iso8601}")
  end
end
