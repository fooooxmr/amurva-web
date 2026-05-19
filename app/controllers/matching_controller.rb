# frozen_string_literal: true

class MatchingController < ApplicationController
  before_action :require_onboarded!
  before_action :require_not_banned!

  def show
    if (paired = blocking_conversation_for_current_user)
      redirect_to conversation_path(paired)
      return
    end

    # Auto-enqueue on GET /matching — устраняет лишний второй клик
    # «Найти собеседника». `Matching::Enqueue#call` идемпотентен
    # (Redis ZADD просто обновит score при повторном вызове), поэтому
    # переход по tabbar / refresh страницы не плодит дубликаты в очереди.
    enqueue_for_current_user!

    @mood = current_user.mood
    @searching = true
    @page_title = t("matching.title")
  end

  def create
    enqueue_for_current_user!
    redirect_to matching_path, flash: { matching_enqueued: true }
  end

  # Cancel an in-flight search. ZREM из всех языковых очередей юзера.
  # Идемпотентен: повторный вызов вернётся в /matching и просто
  # перерисует CTA «Начать поиск» (status: idle).
  def destroy
    Matching::Dequeue.new(
      mood: current_user.mood,
      user_id: current_user.anon_id,
      languages: current_user.effective_languages
    ).call
    redirect_to root_path, notice: t("matching.cancelled")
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

  # Активный (`ended_at IS NULL`) чат «забирает» страницу /matching и
  # ведёт юзера обратно в свой чат — это и эфемерные, и не закрытые
  # persistent (если такие вдруг остались). После mutual favorite
  # promote ставит `ended_at` и `end_reason="promoted"`, поэтому
  # persistent перестают быть «активными» и больше не блокируют
  # поиск нового собеседника — сохранённый чат живёт в /favorites.
  def blocking_conversation_for_current_user
    return nil unless current_user

    Conversation
      .active_for(current_user.anon_id)
      .order(created_at: :desc)
      .first
  end

  def enqueue_for_current_user!
    languages = current_user.effective_languages
    Matching::Enqueue.new(
      mood: current_user.mood,
      user_id: current_user.anon_id,
      languages: languages
    ).call
    # Дёргаем TryPair для каждой выбранной языковой очереди — каждая
    # вызывается одним job'ом, чтобы выполнение по конкретному `:lang`
    # шло независимо. `TryPairJob.perform_later(mood)` без lang сохранён
    # ради обратной совместимости со специями/legacy-вызовами.
    languages.each { |lang| Matching::TryPairJob.perform_later(current_user.mood, lang) }
  end
end
