# frozen_string_literal: true

# CSP violation report endpoint. Browsers POST a JSON payload describing
# blocked requests. We log them so we can fix the policy without breaking
# legitimate users during the report-only roll-out.
class CspViolationsController < ApplicationController
  skip_before_action :verify_authenticity_token
  skip_before_action :ensure_anon_id_cookie

  def create
    payload = begin
      request.body.read.to_s.first(4_000)
    rescue StandardError
      "(unreadable)"
    end
    Rails.logger.warn("CSP-Violation #{payload}")
    head :no_content
  end
end
