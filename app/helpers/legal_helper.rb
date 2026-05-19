# frozen_string_literal: true

module LegalHelper
  def canonical_legal_url(slug:, locale:)
    host = Rails.application.routes.default_url_options[:host] || "maskchat.app"
    proto = Rails.application.routes.default_url_options[:protocol] || "https"
    path = locale == I18n.default_locale ? "/legal/#{slug}" : "/#{locale}/legal/#{slug}"
    "#{proto}://#{host}#{path}"
  end
end
