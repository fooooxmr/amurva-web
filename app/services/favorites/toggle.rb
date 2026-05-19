# frozen_string_literal: true

module Favorites
  # Adds the peer to the actor's favorites list, or removes it (soft-delete)
  # when already present. Idempotent and safe under concurrent calls (the DB
  # uniqueness index on `(user_anon_id, peer_anon_id) WHERE removed_at IS NULL`
  # is the source of truth).
  class Toggle
    Result = Struct.new(:state, :favorite, :error, keyword_init: true) do
      def ok?
        error.nil?
      end
    end

    def initialize(actor_anon_id:, peer_anon_id:)
      @actor_anon_id = actor_anon_id.to_s
      @peer_anon_id = peer_anon_id.to_s
    end

    def call
      return failure(:invalid) if @actor_anon_id.blank? || @peer_anon_id.blank?
      return failure(:invalid) if @actor_anon_id == @peer_anon_id

      Favorite.transaction do
        existing = Favorite.where(user_anon_id: @actor_anon_id, peer_anon_id: @peer_anon_id)
                           .order(created_at: :desc)
                           .first

        if existing&.alive?
          existing.soft_destroy!
          Result.new(state: :removed, favorite: existing)
        else
          fav = existing&.update!(removed_at: nil) && existing if existing
          fav ||= Favorite.create!(
            user_anon_id: @actor_anon_id,
            peer_anon_id: @peer_anon_id
          )
          Result.new(state: :added, favorite: fav)
        end
      end
    rescue ActiveRecord::RecordInvalid => e
      failure(:invalid, e.record&.errors&.full_messages&.join(", "))
    end

    private

    def failure(code, message = nil)
      Result.new(state: nil, favorite: nil, error: { code: code, message: message })
    end
  end
end
