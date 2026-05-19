# frozen_string_literal: true

# Block UK traffic until highly effective age assurance is implemented
# (UK Online Safety Act 2023 s. 12, ADR-0016). Detection is best-effort:
# - Cloudflare `CF-IPCountry` header is authoritative when present.
# - Allow legal pages and the explanation page through, so UK users can
#   still read why they're blocked.
#
# Bypass via ENV["UK_GEOBLOCK_DISABLED"]=1 for staging.
module UkGeoblock
  extend ActiveSupport::Concern

  ALLOWED_PATHS = %w[
    /blocked/uk
    /legal
    /en/legal
    /report
    /dsr-request
    /health
    /sitemap.xml
    /robots.txt
    /up
  ].freeze

  included do
    before_action :enforce_uk_geoblock
  end

  private

  def enforce_uk_geoblock
    return if ENV["UK_GEOBLOCK_DISABLED"] == "1"
    return if ALLOWED_PATHS.any? { |p| request.path == p || request.path.start_with?("#{p}/") }
    return unless detected_country == "GB"

    redirect_to "/blocked/uk", status: :see_other
  end

  def detected_country
    @detected_country ||= request.headers["CF-IPCountry"].to_s.upcase.presence
  end
end
