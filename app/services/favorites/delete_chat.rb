# frozen_string_literal: true

module Favorites
  # Removes a saved conversation from /favorites with two modes:
  #
  # - `scope: :self` — soft-hide for the actor only. The persistent
  #   messages stay (peer can still see them) and the actor's
  #   `Favorite` row is soft-deleted.
  # - `scope: :all` — hard-delete the entire persistent transcript,
  #   end the conversation for both peers, and soft-delete both
  #   `Favorite` rows. Use when a user wants the whole chat gone.
  #
  # Either way the actor disappears from the saved-list. See
  # `docs/specs/20260519-e5-v2-deep-redesign.md` and ADR-0013.
  class DeleteChat
    Result = Struct.new(:ok?, :error, keyword_init: true)

    SCOPES = %i[self all].freeze

    def initialize(actor_anon_id:, peer_anon_id:, scope: :self)
      @actor_anon_id = actor_anon_id.to_s
      @peer_anon_id  = peer_anon_id.to_s
      @scope         = scope.to_sym
    end

    def call
      return failure(:invalid) unless SCOPES.include?(@scope)
      return failure(:invalid) if @actor_anon_id.blank? || @peer_anon_id.blank?

      conversation = latest_conversation
      return failure(:not_found) unless conversation

      Conversation.transaction do
        case @scope
        when :self
          hide_for_actor(conversation)
        when :all
          hard_delete(conversation)
        end
      end

      success
    end

    private

    def latest_conversation
      Conversation
        .where(
          "(peer_a_anon_id = :me AND peer_b_anon_id = :them) OR (peer_a_anon_id = :them AND peer_b_anon_id = :me)",
          me: @actor_anon_id, them: @peer_anon_id
        )
        .order(created_at: :desc)
        .first
    end

    def hide_for_actor(conversation)
      PersistentMessage
        .where(conversation_id: conversation.id)
        .find_each { |m| m.update!(hidden_for: Array(m.hidden_for) | [ @actor_anon_id ]) }

      Favorite.alive
              .where(user_anon_id: @actor_anon_id, peer_anon_id: @peer_anon_id)
              .find_each(&:soft_destroy!)
    end

    def hard_delete(conversation)
      PersistentMessage.where(conversation_id: conversation.id).delete_all

      if conversation.ended_at.nil?
        conversation.update!(ended_at: Time.current, end_reason: "ended", persistent: false)
      else
        conversation.update!(persistent: false)
      end

      Favorite.alive
              .where(
                "(user_anon_id = :me AND peer_anon_id = :them) OR (user_anon_id = :them AND peer_anon_id = :me)",
                me: @actor_anon_id, them: @peer_anon_id
              )
              .find_each(&:soft_destroy!)
    end

    def success
      Result.new(ok?: true, error: nil)
    end

    def failure(code)
      Result.new(ok?: false, error: code)
    end
  end
end
