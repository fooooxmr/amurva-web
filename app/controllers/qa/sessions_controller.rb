# frozen_string_literal: true

module Qa
  # Enable / disable the QA mode for the current browser via a cookie.
  # When `qa_mode=1` is set, `[QA]` buttons become visible across the UI.
  class SessionsController < BaseController
    COOKIE = :qa_mode
    ADMIN_EMAIL = "admin@amurva.local"

    def enable
      cookies[COOKIE] = {
        value: "1",
        httponly: false,
        same_site: :lax,
        expires: 30.days.from_now
      }
      redirect_back fallback_location: root_path, notice: "[QA] Test kit включён."
    end

    def disable
      cookies.delete(COOKIE)
      redirect_back fallback_location: root_path, notice: "[QA] Test kit выключен."
    end

    def login_admin
      password = Rails.application.config.x.qa_admin_password
      admin = AdminUser.find_or_create_by!(email: ADMIN_EMAIL) do |a|
        a.password = password
        a.password_confirmation = password
      end
      sign_in(admin)
      redirect_to admin_root_path, notice: "[QA] Залогинены как #{admin.email}."
    end
  end
end
