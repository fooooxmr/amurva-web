# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Message reactions", type: :request do
  let(:user) { create(:user, :onboarded) }
  let(:peer) { create(:user, :onboarded) }
  let(:conversation) do
    create(:conversation,
           peer_a_anon_id: user.anon_id,
           peer_b_anon_id: peer.anon_id)
  end
  let(:mid) { ULID.generate }

  before do
    allow_any_instance_of(ApplicationController).to receive(:anon_id).and_return(user.anon_id)
    allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(user)
  end

  describe "POST /conversations/:id/reactions" do
    it "создаёт реакцию и broadcast'ит snapshot" do
      expect do
        post conversation_reactions_path(conversation),
             params: { mid: mid, emoji: "👍" }
      end.to have_broadcasted_to(conversation).from_channel(ConversationChannel).with(
        hash_including(event: "reaction_updated", mid: mid, reactions: { "👍" => 1 })
      )
      expect(response).to have_http_status(:ok)
    end

    it "повторный POST снимает реакцию (toggle)" do
      post conversation_reactions_path(conversation), params: { mid: mid, emoji: "👍" }
      expect(MessageReaction.count).to eq(1)

      post conversation_reactions_path(conversation), params: { mid: mid, emoji: "👍" }
      expect(MessageReaction.count).to eq(0)
      expect(response).to have_http_status(:ok)
    end

    it "отклоняет неизвестный emoji" do
      post conversation_reactions_path(conversation), params: { mid: mid, emoji: "🦄" }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "forbidden для non-participant'а" do
      stranger = create(:user, :onboarded)
      allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(stranger)
      allow_any_instance_of(ApplicationController).to receive(:anon_id).and_return(stranger.anon_id)

      post conversation_reactions_path(conversation), params: { mid: mid, emoji: "👍" }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
