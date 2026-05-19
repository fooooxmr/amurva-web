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

    it "shows IP fingerprint when last_ip_hash is present" do
      user.update!(last_ip_hash: "a" * 64)
      get admin_user_path(user.anon_id)
      expect(response.body).to include("IP-отпечаток")
      expect(response.body).to include("aaaaaaaaaaaa")
    end

    it "shows new moderation actions (ip_ban, unban)" do
      get admin_user_path(user.anon_id)
      expect(response.body).to include("IP-бан")
      expect(response.body).to include("Снять бан")
    end
  end

  describe "GET /admin/users (filters)" do
    before do
      create(:user, :onboarded, banned_until: 1.day.from_now, nickname: "BannedFox")
      create(:user, :onboarded, abuse_score: 80, nickname: "AbuserBee")
      create(:user, :onboarded, last_seen_at: 1.hour.ago, nickname: "RecentRabbit")
    end

    it "filters by banned" do
      get admin_users_path(filter: "banned")
      expect(response.body).to include("BannedFox")
      expect(response.body).not_to include("AbuserBee")
    end

    it "filters by abusive" do
      get admin_users_path(filter: "abusive")
      expect(response.body).to include("AbuserBee")
      expect(response.body).not_to include("RecentRabbit")
    end

    it "filters by recent" do
      get admin_users_path(filter: "recent")
      expect(response.body).to include("RecentRabbit")
    end
  end

  describe "POST /admin/users/:anon_id/moderate (ip_ban)" do
    let(:target) { create(:user, :onboarded, last_ip_hash: "ip-hash-#{SecureRandom.hex(16)}") }

    it "bans the user and adds last_ip_hash to Redis ip_ban set" do
      redis = Rails.application.config.redis
      redis.del(Admin::ApplyModeration::IP_BAN_REDIS_KEY)

      post admin_user_moderate_path(target.anon_id), params: { moderation_action: "ip_ban" }

      target.reload
      expect(target.banned?).to be true
      expect(redis.sismember(Admin::ApplyModeration::IP_BAN_REDIS_KEY, target.last_ip_hash)).to be true
    ensure
      redis.del(Admin::ApplyModeration::IP_BAN_REDIS_KEY)
    end

    it "unban снимает и user-ban и IP-hash" do
      redis = Rails.application.config.redis
      target.update!(banned_until: 1.day.from_now)
      redis.sadd(Admin::ApplyModeration::IP_BAN_REDIS_KEY, target.last_ip_hash)

      post admin_user_moderate_path(target.anon_id), params: { moderation_action: "unban" }

      target.reload
      expect(target.banned?).to be false
      expect(redis.sismember(Admin::ApplyModeration::IP_BAN_REDIS_KEY, target.last_ip_hash)).to be false
    ensure
      redis.del(Admin::ApplyModeration::IP_BAN_REDIS_KEY)
    end
  end
end
