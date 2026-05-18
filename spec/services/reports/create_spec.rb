# frozen_string_literal: true

require "rails_helper"

RSpec.describe Reports::Create do
  let(:alice) { create(:user, :onboarded) }
  let(:bob) { create(:user, :onboarded) }
  let(:conversation) do
    a, b = [ alice.anon_id, bob.anon_id ].minmax
    create(:conversation, peer_a_anon_id: a, peer_b_anon_id: b)
  end
  let(:redis) { MockRedis.new }

  before do
    Messages::Send.new(
      conversation_id: conversation.id,
      sender_anon_id: alice.anon_id,
      body: "bad stuff",
      redis: redis
    ).call
  end

  it "creates a pending report, snapshots messages, and ends the conversation" do
    before_score = bob.abuse_score

    outcome = described_class.new(
      conversation_id: conversation.id,
      reporter_anon_id: alice.anon_id,
      target_anon_id: bob.anon_id,
      reason: "harassment",
      redis: redis
    ).call

    expect(outcome).to be_ok
    expect(outcome.report).to be_persisted
    expect(outcome.report.status).to eq("pending")
    expect(conversation.reload.ended_at).to be_present
    expect(conversation.flagged).to be(true)
    expect(FlaggedMessage.where(conversation_id: conversation.id).count).to eq(1)
    expect(bob.reload.abuse_score).to eq(before_score + 10)
  end
end
