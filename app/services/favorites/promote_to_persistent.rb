# frozen_string_literal: true

module Favorites
  # When both peers in a chat have each other as alive `Favorite`s, mark
  # the active conversation as persistent (ADR-0013). Backfills the
  # Redis transcript into `persistent_messages` so the saved chat starts
  # from "right now" rather than an empty page.
  class PromoteToPersistent
    Result = Struct.new(:promoted?, :conversation, keyword_init: true)

    def initialize(actor_anon_id:, peer_anon_id:)
      @actor_anon_id = actor_anon_id.to_s
      @peer_anon_id  = peer_anon_id.to_s
    end

    def call
      return Result.new(promoted?: false, conversation: nil) unless mutual?

      conversation = active_conversation
      return Result.new(promoted?: false, conversation: nil) unless conversation
      return Result.new(promoted?: false, conversation: conversation) if conversation.persistent?

      Conversation.transaction do
        conversation.update!(persistent: true)
        backfill(conversation)
        # Активная сессия закрывается: с этого момента продолжать
        # переписку можно только через /favorites. Это решение из
        # фидбэка владельца («когда оба добавили — текущий разговор
        # завершается, чат переезжает в избранное»). Persistent +
        # ended_at не мешает читать/писать сообщения — см.
        # ConversationsController#show и Messages::Send: они не
        # считают persistent-чат «закрытым» (только архивированным
        # после promote).
        if conversation.ended_at.blank?
          conversation.update!(ended_at: Time.current, end_reason: "promoted")
        end
      end

      broadcast(conversation)
      Result.new(promoted?: true, conversation: conversation)
    end

    private

    def mutual?
      Favorite.alive.exists?(user_anon_id: @actor_anon_id, peer_anon_id: @peer_anon_id) &&
        Favorite.alive.exists?(user_anon_id: @peer_anon_id, peer_anon_id: @actor_anon_id)
    end

    def active_conversation
      Conversation
        .active_for(@actor_anon_id)
        .for_peer(@peer_anon_id)
        .order(created_at: :desc)
        .first
    end

    def backfill(conversation)
      redis_messages = Messages::Store.new(conversation.id).recent(limit: 200)
      return if redis_messages.empty?

      Messages::PersistentStore.new(conversation.id).backfill_from_redis(redis_messages)
    end

    def broadcast(conversation)
      ConversationChannel.broadcast_to(conversation, {
                                         event: "promoted_to_persistent",
                                         conversation_id: conversation.id
                                       })
    rescue StandardError => e
      Rails.logger.warn("PromoteToPersistent broadcast failed: #{e.message}")
    end
  end
end
