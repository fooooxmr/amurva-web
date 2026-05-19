# frozen_string_literal: true

module Favorites
  # Returns an enriched list of favorites for an actor: the peer's public
  # snapshot (mood, bio, interests) plus their latest conversation and
  # mutual-favorite status. Used by FavoritesController#index.
  class List
    Entry = Struct.new(
      :favorite, :peer, :latest_conversation, :mutual, :common_interests,
      keyword_init: true
    ) do
      def mutual?
        mutual
      end
    end

    def initialize(actor_anon_id:)
      @actor_anon_id = actor_anon_id.to_s
    end

    def call
      favorites = Favorite.alive
                          .where(user_anon_id: @actor_anon_id)
                          .order(Arel.sql("COALESCE(last_message_at, created_at) DESC"))
      return [] if favorites.empty?

      peer_ids = favorites.pluck(:peer_anon_id)
      peers = User.where(anon_id: peer_ids).index_by(&:anon_id)
      mutual_set = Favorite.alive
                           .where(user_anon_id: peer_ids, peer_anon_id: @actor_anon_id)
                           .pluck(:user_anon_id)
                           .to_set
      actor = User.find_by(anon_id: @actor_anon_id)
      my_tags = Array(actor&.interest_tags).map(&:to_s)

      favorites.map do |fav|
        peer = peers[fav.peer_anon_id]
        Entry.new(
          favorite: fav,
          peer: peer,
          latest_conversation: latest_conversation_for(fav.peer_anon_id),
          mutual: mutual_set.include?(fav.peer_anon_id),
          common_interests: peer ? (my_tags & Array(peer.interest_tags).map(&:to_s)) : []
        )
      end
    end

    private

    def latest_conversation_for(peer_id)
      Conversation
        .where("(peer_a_anon_id = :me AND peer_b_anon_id = :them) OR (peer_a_anon_id = :them AND peer_b_anon_id = :me)",
               me: @actor_anon_id, them: peer_id)
        .order(started_at: :desc)
        .first
    end
  end
end
