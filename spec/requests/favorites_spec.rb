# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Favorites", type: :request do
  let(:me)   { create(:user, :onboarded) }
  let(:peer) { create(:user, :onboarded, bio: "Сова и тёплый чай.") }

  before { sign_in_anon!(me) }

  describe "GET /favorites" do
    it "renders the empty state when there are no favorites" do
      get favorites_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("favorites.empty_title"))
    end

    it "lists active favorites with peer bio" do
      create(:favorite, user_anon_id: me.anon_id, peer_anon_id: peer.anon_id)

      get favorites_path

      expect(response.body).to include(peer.bio)
    end

    it "redirects unonboarded users to onboarding" do
      allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(create(:user))

      get favorites_path

      expect(response).to redirect_to(age_onboarding_path)
    end
  end

  describe "POST /favorites" do
    it "adds the peer to favorites" do
      expect do
        post favorites_path, params: { peer_anon_id: peer.anon_id }
      end.to change { Favorite.alive.count }.by(1)

      expect(flash[:notice]).to eq(I18n.t("favorites.flash.added"))
    end

    it "is idempotent: a second call toggles to removed" do
      post favorites_path, params: { peer_anon_id: peer.anon_id }
      post favorites_path, params: { peer_anon_id: peer.anon_id }

      expect(Favorite.alive.where(user_anon_id: me.anon_id, peer_anon_id: peer.anon_id)).to be_empty
    end
  end

  describe "DELETE /favorites/:peer_anon_id" do
    it "soft-removes the favorite when present" do
      create(:favorite, user_anon_id: me.anon_id, peer_anon_id: peer.anon_id)

      expect do
        delete favorite_path(peer_anon_id: peer.anon_id)
      end.to change { Favorite.alive.count }.by(-1)
    end
  end

  describe "POST /favorites with mutual existing favorite" do
    let!(:conversation) do
      create(
        :conversation,
        peer_a_anon_id: [ me.anon_id, peer.anon_id ].min,
        peer_b_anon_id: [ me.anon_id, peer.anon_id ].max
      )
    end

    before do
      Favorite.create!(user_anon_id: peer.anon_id, peer_anon_id: me.anon_id)
    end

    it "promotes the active conversation to persistent" do
      expect do
        post favorites_path, params: { peer_anon_id: peer.anon_id }
      end.to change { conversation.reload.persistent? }.from(false).to(true)
    end
  end

  describe "DELETE /favorites/delete_chat" do
    let!(:conversation) do
      create(
        :conversation,
        peer_a_anon_id: [ me.anon_id, peer.anon_id ].min,
        peer_b_anon_id: [ me.anon_id, peer.anon_id ].max,
        persistent: true
      )
    end

    before do
      Favorite.create!(user_anon_id: me.anon_id, peer_anon_id: peer.anon_id)
      Favorite.create!(user_anon_id: peer.anon_id, peer_anon_id: me.anon_id)
    end

    it "removes the chat on the actor's side when scope=self" do
      delete delete_chat_favorites_path, params: { peer_anon_id: peer.anon_id, scope: "self" }

      expect(Favorite.alive.where(user_anon_id: me.anon_id, peer_anon_id: peer.anon_id)).to be_empty
      expect(Favorite.alive.where(user_anon_id: peer.anon_id, peer_anon_id: me.anon_id)).to exist
    end

    it "removes the chat for both when scope=all" do
      delete delete_chat_favorites_path, params: { peer_anon_id: peer.anon_id, scope: "all" }

      expect(conversation.reload.ended_at).to be_present
      expect(Favorite.alive.where(user_anon_id: me.anon_id, peer_anon_id: peer.anon_id)).to be_empty
      expect(Favorite.alive.where(user_anon_id: peer.anon_id, peer_anon_id: me.anon_id)).to be_empty
    end
  end

  describe "POST /favorites/block_peer" do
    let!(:conversation) do
      create(
        :conversation,
        peer_a_anon_id: [ me.anon_id, peer.anon_id ].min,
        peer_b_anon_id: [ me.anon_id, peer.anon_id ].max
      )
    end

    before { Favorite.create!(user_anon_id: me.anon_id, peer_anon_id: peer.anon_id) }

    it "blocks the peer and removes the favorite on the actor's side" do
      post block_peer_favorites_path, params: { peer_anon_id: peer.anon_id }

      redis = Rails.application.config.redis
      expect(redis.sismember("block:user:#{me.anon_id}", peer.anon_id)).to be true
      expect(Favorite.alive.where(user_anon_id: me.anon_id, peer_anon_id: peer.anon_id)).to be_empty
    end
  end

  describe "POST /favorites/report" do
    let!(:conversation) do
      create(
        :conversation,
        peer_a_anon_id: [ me.anon_id, peer.anon_id ].min,
        peer_b_anon_id: [ me.anon_id, peer.anon_id ].max
      )
    end

    before { Favorite.create!(user_anon_id: me.anon_id, peer_anon_id: peer.anon_id) }

    it "creates a Report and hides the chat on the actor's side" do
      expect do
        post report_favorites_path, params: { peer_anon_id: peer.anon_id, reason: "harassment" }
      end.to change(Report, :count).by(1)

      expect(Favorite.alive.where(user_anon_id: me.anon_id, peer_anon_id: peer.anon_id)).to be_empty
    end
  end
end
