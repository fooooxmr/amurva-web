# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include UkGeoblock
  include IpTracking

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  ANON_ID_COOKIE = :anon_id

  around_action :switch_locale
  before_action :ensure_anon_id_cookie

  # default_url_options keeps :locale segment in generated URLs when set.
  def default_url_options
    if params[:locale] && I18n.available_locales.map(&:to_s).include?(params[:locale])
      { locale: params[:locale] }
    else
      {}
    end
  end

  private

  def switch_locale(&action)
    locale = params[:locale]&.to_sym
    locale = I18n.default_locale unless I18n.available_locales.include?(locale)
    I18n.with_locale(locale, &action)
  end

  def ensure_anon_id_cookie
    return if cookies.signed[ANON_ID_COOKIE].present?

    cookies.signed.permanent[ANON_ID_COOKIE] = {
      value: ULID.generate,
      httponly: true,
      secure: Rails.env.production? || Rails.env.staging?,
      same_site: :lax
    }
  end

  def anon_id
    cookies.signed[ANON_ID_COOKIE]
  end

  def current_user
    @current_user ||= User.find_by(anon_id: anon_id)
  end

  helper_method :current_user, :anon_id

  def after_sign_in_path_for(resource)
    return admin_root_path if resource.is_a?(AdminUser)

    super
  end
end
