# frozen_string_literal: true

require "rails_helper"

RSpec.describe Messages::ToggleReaction do
  let(:alice) { create(:user, :onboarded) }
  let(:bob)   { create(:user, :onboarded) }
  let(:conversation) do
    create(:conversation,
           peer_a_anon_id: alice.anon_id,
           peer_b_anon_id: bob.anon_id)
  end
  let(:mid) { ULID.generate }

  def service(emoji:, who: alice)
    described_class.new(
      conversation: conversation,
      mid: mid,
      anon_id: who.anon_id,
      emoji: emoji
    )
  end

  it "создаёт реакцию если её ещё нет" do
    result = service(emoji: "👍").call
    expect(result).to be_ok
    expect(result.state).to eq({ "👍" => 1 })
    expect(MessageReaction.count).to eq(1)
  end

  it "снимает реакцию при повторном toggle (idempotent toggle)" do
    service(emoji: "👍").call
    expect(MessageReaction.count).to eq(1)

    result = service(emoji: "👍").call
    expect(result).to be_ok
    expect(result.state).to eq({})
    expect(MessageReaction.count).to eq(0)
  end

  it "разные пользователи накапливают на одну реакцию (count=2)" do
    service(emoji: "👍").call
    service(emoji: "👍", who: bob).call
    expect(MessageReaction.tally_for_mids([ mid ])[mid]["👍"]).to eq(2)
  end

  it "отклоняет неизвестный emoji" do
    result = service(emoji: "🤡").call
    expect(result).not_to be_ok
    expect(result.error).to eq(:invalid_emoji)
  end

  it "отклоняет non-participant'а" do
    stranger = create(:user, :onboarded)
    result = service(emoji: "👍", who: stranger).call
    expect(result).not_to be_ok
    expect(result.error).to eq(:forbidden)
  end

  it "отклоняет пустой mid" do
    result = described_class.new(
      conversation: conversation,
      mid: "",
      anon_id: alice.anon_id,
      emoji: "👍"
    ).call

    expect(result).not_to be_ok
    expect(result.error).to eq(:mid_required)
  end
end
