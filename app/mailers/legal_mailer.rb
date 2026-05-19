# frozen_string_literal: true

class LegalMailer < ApplicationMailer
  ABUSE_INBOX   = "abuse@maskchat.app"
  PRIVACY_INBOX = "privacy@maskchat.app"

  def report_received
    @report = params[:report]
    mail to: ABUSE_INBOX,
         reply_to: @report.contact_email.presence || ABUSE_INBOX,
         subject: "[Report #{@report.public_id}] #{@report.category}"
  end

  def dsr_received
    @dsr = params[:dsr]
    mail to: PRIVACY_INBOX,
         reply_to: @dsr.contact_email,
         subject: "[DSR #{@dsr.public_id}] #{@dsr.request_type} (#{@dsr.jurisdiction})"
  end
end
