# frozen_string_literal: true

class ConversationsController < ApplicationController
  before_action :require_onboarded!
  before_action :set_conversation

  def show
    head :forbidden unless participant?(@conversation)

    @self_anon_id = current_user.anon_id
    @peer_anon_id = peer_anon_id
    @peer = User.find_by(anon_id: @peer_anon_id)
    @common_interests = compute_common_interests
    @persistent = @conversation.persistent?
    # Persistent-чат после promote имеет `ended_at`, но это «архивный»
    # маркер: для UI он остаётся обычным открытым чатом, в котором
    # можно писать и отвечать (его второй жизненный цикл — продолжение
    # из «Избранного»). По-настоящему `ended` мы считаем только
    # эфемерные чаты с `ended_at`.
    @ended = @conversation.ended_at.present? && !@persistent
    @messages = load_messages
    # E11: реакции грузим одним батчем — `tally_for_mids` группирует
    # `MessageReaction` по (mid, emoji) и возвращает компактный hash,
    # ровно то, что нужно view'хе.
    @reactions_by_mid = MessageReaction.tally_for_mids(@messages.map { |m| m[:id] }.compact)
    @reactions_by_mid_for_me = my_reactions(@messages, @self_anon_id)
    @favorite = Favorite.alive
                        .find_by(user_anon_id: @self_anon_id, peer_anon_id: @peer_anon_id)
    @mutual_favorite = @favorite.present? &&
                       Favorite.alive.exists?(user_anon_id: @peer_anon_id,
                                              peer_anon_id: @self_anon_id)
    @page_title = t("conversations.title")
  end

  def end
    outcome = Conversations::End.new(
      conversation_id: @conversation.id,
      actor_anon_id: current_user.anon_id
    ).call

    # Quick action «Завершить и начать новый поиск»: после успешного
    # завершения сразу редиректим на /matching, который теперь
    # auto-enqueue'ит юзера (см. MatchingController#show). Один клик
    # вместо двух — частый паттерн «next, next, next», который раньше
    # ломал привычный flow.
    if outcome.respond_to?(:ok?) ? outcome.ok? : outcome
      if ActiveModel::Type::Boolean.new.cast(params[:next])
        redirect_to matching_path, notice: t("conversations.flash.ended_and_searching")
        return
      end
    end

    redirect_after_action(outcome, notice: t("conversations.flash.ended"))
  end

  def report
    target = peer_anon_id
    outcome = Reports::Create.new(
      conversation_id: @conversation.id,
      reporter_anon_id: current_user.anon_id,
      target_anon_id: target,
      reason: params.require(:reason)
    ).call

    redirect_after_action(outcome, notice: t("conversations.flash.reported"))
  end

  def block
    target = peer_anon_id
    block_outcome = Users::BlockPeer.new(
      blocker_anon_id: current_user.anon_id,
      blocked_anon_id: target
    ).call

    unless block_outcome.ok?
      redirect_to conversation_path(@conversation), alert: t("conversations.errors.block_failed")
      return
    end

    Conversations::End.new(
      conversation_id: @conversation.id,
      actor_anon_id: current_user.anon_id,
      reason: "ended"
    ).call

    redirect_to root_path, notice: t("conversations.flash.blocked")
  end

  private

  def set_conversation
    @conversation = Conversation.find(params[:id])
  end

  # For mutual-favorite (persistent) conversations we merge the durable
  # `persistent_messages` (PG, encrypted) with anything that's still only
  # in the in-flight Redis transcript, so the chat never feels reset to
  # the moment of promotion. For non-persistent chats we keep the legacy
  # ephemeral Redis-only path.
  def load_messages
    redis_store = Messages::Store.new(@conversation.id)
    redis_store.touch! unless @ended

    if @persistent
      persistent = Messages::PersistentStore.new(@conversation.id)
                                            .recent_for(@self_anon_id)
      ephemeral = redis_store.recent(viewer_anon_id: @self_anon_id)
      merge_messages(persistent, ephemeral)
    else
      redis_store.recent(viewer_anon_id: @self_anon_id)
    end
  end

  # Persistent + Redis stores can briefly overlap (Redis hasn't expired
  # yet after a message was double-written). De-dupe by (sender, at, body)
  # so we don't double-render the last few lines.
  def merge_messages(persistent, ephemeral)
    seen = persistent.to_set { |m| [ m[:sender], m[:at].to_s[0, 19], m[:body] ] }
    only_in_redis = ephemeral.reject { |m| seen.include?([ m[:sender], m[:at].to_s[0, 19], m[:body] ]) }
    (persistent + only_in_redis).sort_by { |m| m[:at].to_s }
  end

  def peer_anon_id
    if @conversation.peer_a_anon_id == current_user.anon_id
      @conversation.peer_b_anon_id
    else
      @conversation.peer_a_anon_id
    end
  end

  def redirect_after_action(outcome, notice:)
    if outcome.ok?
      redirect_to root_path, notice: notice
    elsif outcome.error == :forbidden
      head :forbidden
    else
      redirect_to conversation_path(@conversation), alert: t("conversations.errors.generic")
    end
  end

  def require_onboarded!
    return if current_user&.age_confirmed?

    redirect_to age_onboarding_path
  end

  def participant?(conversation)
    [ conversation.peer_a_anon_id, conversation.peer_b_anon_id ].include?(current_user.anon_id)
  end

  # @return [Hash<mid, Array<emoji>>] список emoji, которые поставил
  # сам current_user — нужен фронту, чтобы подсветить «active» state
  # на своих реакциях.
  def my_reactions(messages, anon_id)
    mids = messages.map { |m| m[:id] }.compact
    return {} if mids.empty?

    MessageReaction
      .where(mid: mids, anon_id: anon_id)
      .pluck(:mid, :emoji)
      .group_by(&:first)
      .transform_values { |pairs| pairs.map(&:last) }
  end

  def compute_common_interests
    return [] if current_user.nil? || @peer.nil?

    mine = Array(current_user.interest_tags).map(&:to_s)
    theirs = Array(@peer.interest_tags).map(&:to_s)
    (mine & theirs).take(6)
  end
end
