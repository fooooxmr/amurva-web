# frozen_string_literal: true

class FavoritesController < ApplicationController
  before_action :require_onboarded!

  def index
    @entries = Favorites::List.new(actor_anon_id: current_user.anon_id).call
    @page_title = t("favorites.title")
  end

  def create
    peer = params[:peer_anon_id].to_s.presence || params.dig(:favorite, :peer_anon_id).to_s
    result = Favorites::Toggle.new(actor_anon_id: current_user.anon_id, peer_anon_id: peer).call

    if result.ok?
      promote_to_persistent_if_mutual(peer) if result.state == :added
      flash[:notice] = t(result.state == :added ? "favorites.flash.added" : "favorites.flash.removed")
      redirect_back fallback_location: favorites_path
    else
      flash[:alert] = t("favorites.flash.failed")
      redirect_back fallback_location: favorites_path
    end
  end

  def destroy
    peer = params[:peer_anon_id].to_s
    result = Favorites::Toggle.new(actor_anon_id: current_user.anon_id, peer_anon_id: peer).call

    if result.ok? && result.state == :removed
      flash[:notice] = t("favorites.flash.removed")
    else
      flash[:alert] = t("favorites.flash.failed")
    end
    redirect_back fallback_location: favorites_path
  end

  private

  def promote_to_persistent_if_mutual(peer_anon_id)
    Favorites::PromoteToPersistent.new(
      actor_anon_id: current_user.anon_id,
      peer_anon_id: peer_anon_id
    ).call
  end

  def require_onboarded!
    return if current_user&.age_confirmed?

    redirect_to age_onboarding_path
  end
end
