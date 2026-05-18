# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Conversation safety actions", type: :request do
  let(:alice) { create(:user, :onboarded) }
  let(:bob) { create(:user, :onboarded) }
  let(:conversation) do
    a, b = [ alice.anon_id, bob.anon_id ].minmax
    create(:conversation, peer_a_anon_id: a, peer_b_anon_id: b)
  end

  before { sign_in_anon!(alice) }

  describe "POST /conversations/:id/end" do
    it "ends the conversation" do
      post end_conversation_path(conversation)

      expect(response).to redirect_to(root_path)
      expect(conversation.reload.ended_at).to be_present
    end
  end

  describe "POST /conversations/:id/report" do
    it "creates a report" do
      expect do
        post report_conversation_path(conversation), params: { reason: "spam" }
      end.to change(Report, :count).by(1)

      expect(response).to redirect_to(root_path)
    end
  end

  describe "POST /conversations/:id/block" do
    it "blocks the peer" do
      post block_conversation_path(conversation)

      expect(response).to redirect_to(root_path)
      expect(Users::BlockPeer.blocked?(alice.anon_id, bob.anon_id)).to be(true)
    end
  end
end
