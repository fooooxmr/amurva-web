# frozen_string_literal: true

class FavoritesController < ApplicationController
  before_action :require_onboarded!

  def index
    page = (params[:page].presence || 1).to_i
    @list = Favorites::List.new(actor_anon_id: current_user.anon_id, page: page).call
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

  def delete_chat
    peer = params[:peer_anon_id].to_s
    scope = params[:scope].to_s.presence || "self"
    result = Favorites::DeleteChat.new(
      actor_anon_id: current_user.anon_id,
      peer_anon_id: peer,
      scope: scope.to_sym
    ).call

    if result.ok?
      flash[:notice] = t("favorites.flash.deleted_#{scope}")
    else
      flash[:alert] = t("favorites.flash.failed")
    end
    redirect_to favorites_path
  end

  def block_peer
    peer = params[:peer_anon_id].to_s
    block_outcome = Users::BlockPeer.new(
      blocker_anon_id: current_user.anon_id,
      blocked_anon_id: peer
    ).call

    if block_outcome.ok?
      Favorites::DeleteChat.new(
        actor_anon_id: current_user.anon_id,
        peer_anon_id: peer,
        scope: :self
      ).call
      flash[:notice] = t("favorites.flash.blocked")
    else
      flash[:alert] = t("favorites.flash.failed")
    end
    redirect_to favorites_path
  end

  def report
    peer = params[:peer_anon_id].to_s
    reason = params[:reason].to_s
    conversation = latest_conversation_with(peer)
    if conversation && reason.present?
      Reports::Create.new(
        conversation_id: conversation.id,
        reporter_anon_id: current_user.anon_id,
        target_anon_id: peer,
        reason: reason
      ).call
      Favorites::DeleteChat.new(
        actor_anon_id: current_user.anon_id,
        peer_anon_id: peer,
        scope: :self
      ).call
      flash[:notice] = t("favorites.flash.reported")
    else
      flash[:alert] = t("favorites.flash.failed")
    end
    redirect_to favorites_path
  end

  private

  def promote_to_persistent_if_mutual(peer_anon_id)
    Favorites::PromoteToPersistent.new(
      actor_anon_id: current_user.anon_id,
      peer_anon_id: peer_anon_id
    ).call
  end

  def latest_conversation_with(peer_anon_id)
    Conversation
      .where(
        "(peer_a_anon_id = :me AND peer_b_anon_id = :them) OR (peer_a_anon_id = :them AND peer_b_anon_id = :me)",
        me: current_user.anon_id, them: peer_anon_id
      )
      .order(created_at: :desc)
      .first
  end

  def require_onboarded!
    return if current_user&.age_confirmed?

    redirect_to age_onboarding_path
  end
end
