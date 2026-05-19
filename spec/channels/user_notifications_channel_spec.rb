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
end
