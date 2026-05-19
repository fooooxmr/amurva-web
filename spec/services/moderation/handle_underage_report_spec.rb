# frozen_string_literal: true

require "rails_helper"

RSpec.describe Moderation::HandleUnderageReport do
  let(:user) { create(:user, :onboarded) }
  let(:peer) { create(:user, :onboarded) }
  let(:conversation) do
    create(:conversation,
           peer_a_anon_id: user.anon_id,
           peer_b_anon_id: peer.anon_id,
           mood: "talk")
  end

  subject(:service) do
    described_class.new(
      sender_anon_id: user.anon_id,
      conversation: conversation,
      body: "мне 16",
      reasons: [ :underage_pattern_0 ]
    )
  end

  it "создаёт системный Report с reason=underage_self_report" do
    expect { service.call }.to change(Report, :count).by(1)
    report = Report.last
    expect(report.reason).to eq("underage_self_report")
    expect(report.reporter_anon_id).to eq(Report::SYSTEM_REPORTER)
    expect(report.target_anon_id).to eq(user.anon_id)
    expect(report.status).to eq("pending")
  end

  it "ставит temp-ban на 24 часа и +200 abuse_score" do
    abuse_before = user.abuse_score
    service.call

    user.reload
    expect(user.banned?).to be true
    expect(user.banned_until).to be_within(1.minute).of(24.hours.from_now)
    expect(user.abuse_score).to eq(abuse_before + 200)
  end

  it "создаёт FlaggedMessage с reason=underage_self_report" do
    expect { service.call }.to change(FlaggedMessage, :count).by(1)
    fm = FlaggedMessage.last
    expect(fm.reason).to eq("underage_self_report")
    expect(fm.conversation_id).to eq(conversation.id)
  end

  it "логирует ModerationAction action=auto_temp_ban, actor=system" do
    expect { service.call }.to change(ModerationAction, :count).by(1)
    action = ModerationAction.last
    expect(action.action).to eq("auto_temp_ban")
    expect(action.actor_type).to eq("system")
    expect(action.target_anon_id).to eq(user.anon_id)
    expect(action.reason).to include("underage_self_report")
  end

  it "атомарна: если Report упадёт, ban не применится" do
    allow(User).to receive(:find_by).with(anon_id: user.anon_id).and_call_original
    allow(Report).to receive(:create!).and_raise(ActiveRecord::RecordInvalid.new(Report.new))

    expect { service.call }.to raise_error(ActiveRecord::RecordInvalid)
    user.reload
    expect(user.banned?).to be false
  end
end
