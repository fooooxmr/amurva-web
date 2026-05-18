# frozen_string_literal: true

require "rails_helper"

RSpec.describe Conversations::End do
  let(:alice) { create(:user, :onboarded) }
  let(:bob) { create(:user, :onboarded) }
  let(:conversation) do
    a, b = [ alice.anon_id, bob.anon_id ].minmax
    create(:conversation, peer_a_anon_id: a, peer_b_anon_id: b)
  end

  it "marks conversation ended and broadcasts" do
    expect do
      described_class.new(conversation_id: conversation.id, actor_anon_id: alice.anon_id).call
    end.to have_broadcasted_to(conversation).from_channel(ConversationChannel).with(
      hash_including(event: "ended")
    )

    expect(conversation.reload.end_reason).to eq("ended")
  end
end
