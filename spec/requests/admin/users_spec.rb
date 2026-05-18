# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin users", type: :request do
  let(:admin) { create(:admin_user) }
  let(:user) do
    create(
      :user,
      :onboarded,
      mood: "talk",
      abuse_score: 42,
      banned_until: 1.day.from_now
    )
  end

  before { sign_in admin }

  describe "GET /admin/users/:anon_id" do
    it "renders metadata block with anon_id, nickname, mood, abuse_score, banned_until, created_at" do
      get admin_user_path(user.anon_id)

      expect(response).to have_http_status(:ok)
      body = response.body

      expect(body).to include('data-testid="admin-user-metadata"')

      expect(body).to include(user.anon_id)
      expect(body).to include(user.nickname)

      expect(body).to include("Псевдоним")
      expect(body).to include("Анонимный ID")
      expect(body).to include("Настроение")
      expect(body).to include("Abuse-скор")
      expect(body).to include("Бан до")
      expect(body).to include("Создан")

      expect(body).to include("42")

      expect(body).to include(user.banned_until.iso8601)
      expect(body).to include(user.created_at.iso8601)
    end

    it "renders translated mood label, not the raw key" do
      get admin_user_path(user.anon_id)
      expect(response.body).to include("Поговорить")
    end

    it "shows em dash when banned_until is nil" do
      user.update!(banned_until: nil)
      get admin_user_path(user.anon_id)
      expect(response.body).to match(%r{<dt>\s*Бан до\s*</dt>\s*<dd>\s*—\s*</dd>}m)
    end
  end
end
