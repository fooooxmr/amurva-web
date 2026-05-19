# frozen_string_literal: true

require "rails_helper"

RSpec.describe UserNotificationsChannel, type: :channel do
  let(:user) { create(:user, :onboarded) }

  before { stub_connection current_user: user }

  it "confirms subscription and streams from the user's personal bucket" do
    subscribe

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from("user:#{user.anon_id}:notifications")
  end

  describe "presence integration on subscribe + #ping" do
    it "marks user online on subscribe" do
      expect(Presence::Tracker).to receive(:mark_online!).with(user.anon_id).and_return(:transitioned)
      expect(Presence::Tracker).to receive(:touch_last_seen!).with(user)
      expect(Presence::Broadcaster).to receive(:broadcast_status).with(user.anon_id, status: "online")

      subscribe
    end

    it "refresh on #ping does not broadcast" do
      allow(Presence::Tracker).to receive(:mark_online!).and_return(:transitioned, :refreshed)
      allow(Presence::Tracker).to receive(:touch_last_seen!)
      subscribe

      expect(Presence::Broadcaster).not_to receive(:broadcast_status)

      perform :ping
    end
  end
end
