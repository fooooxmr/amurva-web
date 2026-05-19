# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Peer ratings", type: :request do
  let(:user) { create(:user, :onboarded) }
  let(:peer) { create(:user, :onboarded) }
  let(:conversation) do
    create(:conversation,
           peer_a_anon_id: user.anon_id,
           peer_b_anon_id: peer.anon_id,
           ended_at: 1.minute.ago,
           end_reason: "ended")
  end

  before do
    # Подписанную куку в request specs ставим через ApplicationController
    # mock — это самый стабильный путь без коллизий с Devise/Rack::Test.
    allow_any_instance_of(ApplicationController).to receive(:anon_id).and_return(user.anon_id)
    allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(user)
  end

  describe "GET /conversations/:id/rating/new" do
    it "renders форму с sentiment + tags" do
      get new_conversation_rating_path(conversation)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("peer_ratings.new.title"))
      expect(response.body).to include(I18n.t("peer_ratings.sentiments.positive"))
      expect(response.body).to include(I18n.t("peer_ratings.tags.warm"))
    end

    it "показывает «already_rated» если уже оценили" do
      PeerRating.create!(
        id: ULID.generate,
        rater_anon_id: user.anon_id,
        target_anon_id: peer.anon_id,
        conversation_id: conversation.id,
        sentiment: "positive",
        tags: %w[warm]
      )

      get new_conversation_rating_path(conversation)
      expect(response.body).to include(I18n.t("peer_ratings.new.already_rated"))
    end

    it "forbidden если current_user не participant" do
      stranger = create(:user, :onboarded)
      allow_any_instance_of(ApplicationController).to receive(:anon_id).and_return(stranger.anon_id)
      allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(stranger)

      get new_conversation_rating_path(conversation)
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "POST /conversations/:id/rating" do
    it "создаёт PeerRating и редиректит на root" do
      expect {
        post conversation_rating_path(conversation),
             params: { sentiment: "positive", tags: %w[warm funny] }
      }.to change(PeerRating, :count).by(1)

      pr = PeerRating.last
      expect(pr.rater_anon_id).to eq(user.anon_id)
      expect(pr.target_anon_id).to eq(peer.anon_id)
      expect(pr.tags).to match_array(%w[warm funny])
      expect(response).to redirect_to(root_path)
    end

    it "идемпотентен по (rater, target, conversation): не падает на дубликате" do
      post conversation_rating_path(conversation),
           params: { sentiment: "positive", tags: %w[warm] }

      expect {
        post conversation_rating_path(conversation),
             params: { sentiment: "negative", tags: %w[boring] }
      }.not_to change(PeerRating, :count)

      expect(response).to redirect_to(root_path)
    end

    it "санитайзит неизвестные tags (просто игнорирует)" do
      post conversation_rating_path(conversation),
           params: { sentiment: "neutral", tags: %w[warm fake_xss_tag] }

      expect(PeerRating.last.tags).to eq(%w[warm])
    end
  end
end
