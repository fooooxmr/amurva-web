# frozen_string_literal: true

class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  ANON_ID_COOKIE = :anon_id

  before_action :ensure_anon_id_cookie

  private

  def ensure_anon_id_cookie
    return if cookies.signed[ANON_ID_COOKIE].present?

    cookies.signed.permanent[ANON_ID_COOKIE] = {
      value: ULID.generate,
      httponly: true,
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
