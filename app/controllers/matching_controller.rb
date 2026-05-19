# frozen_string_literal: true

class MatchingController < ApplicationController
  before_action :require_onboarded!
  before_action :require_not_banned!

  MAX_PARALLEL_CONVERSATIONS = 3

  def show
    if (paired = blocking_conversation_for_current_user)
      redirect_to conversation_path(paired)
      return
    end

    if at_parallel_limit?
      redirect_to root_path, alert: t("matching.errors.parallel_limit",
                                      limit: MAX_PARALLEL_CONVERSATIONS)
      return
    end

    # Auto-enqueue on GET /matching — устраняет лишний второй клик
    # «Найти собеседника». `Matching::Enqueue#call` идемпотентен
    # (Redis ZADD просто обновит score при повторном вызове), поэтому
    # переход по tabbar / refresh страницы не плодит дубликаты в очереди.
    enqueue_for_current_user!

    @mood = current_user.mood
    @searching = true
    @parallel_count = active_persistent_conversations_count
    @page_title = t("matching.title")
  end

  def create
    if at_parallel_limit?
      redirect_to root_path, alert: t("matching.errors.parallel_limit",
                                      limit: MAX_PARALLEL_CONVERSATIONS)
      return
    end

    enqueue_for_current_user!
    redirect_to matching_path, flash: { matching_enqueued: true }
  end

  private

  def require_onboarded!
    return if current_user&.age_confirmed? && current_user.mood.present?

    redirect_to age_onboarding_path, alert: t("onboarding.errors.complete_first")
  end

  def require_not_banned!
    return unless current_user&.banned?

    redirect_to root_path, alert: t("matching.errors.banned")
  end

  # Returns an active conversation that should pre-empt the matching
  # screen. Non-persistent (ephemeral) chats always do — we redirect
  # straight into them. Persistent (mutual-favorite) chats do NOT block
  # matching, so the user can search for someone new in parallel.
  def blocking_conversation_for_current_user
    return nil unless current_user

    Conversation
      .active_for(current_user.anon_id)
      .where(persistent: false)
      .order(created_at: :desc)
      .first
  end

  def active_persistent_conversations_count
    return 0 unless current_user

    Conversation
      .active_for(current_user.anon_id)
      .where(persistent: true)
      .count
  end

  def at_parallel_limit?
    active_persistent_conversations_count >= MAX_PARALLEL_CONVERSATIONS
  end

  def enqueue_for_current_user!
    Matching::Enqueue.new(mood: current_user.mood, user_id: current_user.anon_id).call
    Matching::TryPairJob.perform_later(current_user.mood)
  end
end
