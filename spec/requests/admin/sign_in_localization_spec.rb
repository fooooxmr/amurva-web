# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin sign-in localization", type: :request do
  let(:admin) { create(:admin_user) }

  describe "GET /admin/sign_in" do
    it "renders sign-in form with Russian copy" do
      get new_admin_user_session_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Вход в админ-панель")
      expect(response.body).to include("Запомнить меня")
      expect(response.body).to include("value=\"Войти\"")
      expect(response.body).not_to include("Log in")
      expect(response.body).not_to include("Remember me")
    end

    it "shows localized 'Email' and 'Пароль' field labels" do
      get new_admin_user_session_path

      expect(response.body).to match(%r{<label[^>]*>\s*Email\s*</label>})
      expect(response.body).to match(%r{<label[^>]*>\s*Пароль\s*</label>})
    end
  end

  describe "POST /admin/sign_in when already authenticated" do
    before { sign_in admin }

    it "redirects with localized flash (no translation_missing)" do
      get new_admin_user_session_path
      follow_redirect!

      expect(response.body).not_to include("translation missing")
      expect(response.body).not_to include("translation_missing")
      expect(flash[:alert]).to eq("Вы уже вошли в систему.")
    end
  end

  describe "POST /admin/sign_in with invalid credentials" do
    it "renders Russian invalid-credentials message" do
      post admin_user_session_path, params: {
        admin_user: { email: "noone@amurva.local", password: "wrong-password-123" }
      }

      expect(response.body).not_to include("Invalid Email or password")
      expect(flash[:alert]).to include("Неверный")
    end
  end
end
