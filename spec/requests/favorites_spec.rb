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
end
