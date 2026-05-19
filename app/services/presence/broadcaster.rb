# frozen_string_literal: true

module Presence
  # Когда юзер appear/disappear, мы хотим сообщить ИМЕННО peer'ам в
  # его активных чатах (а не всему миру). Чтобы не подписывать
  # клиентов на _ещё один_ канал, переиспользуем существующий
  # `user:<anon_id>:notifications` стрим, на который уже подписан
  # `tab_notifications_controller` / новый presence-листенер.
  class Broadcaster
    PRESENCE_PEERS_LIMIT = 50 # safety cap, чтобы не fanout'ить «всем»

    class << self
      def broadcast_status(anon_id, status:)
        peer_anon_ids = peers_for(anon_id)
        peer_anon_ids.each do |peer|
          ActionCable.server.broadcast(
            "user:#{peer}:notifications",
            { event: "presence", anon_id: anon_id, status: status }
          )
        end
      end

      private

      # Активные собеседники = вторая сторона любого «не ended»
      # ephemeral-чата ИЛИ persistent-чата. Берём из БД, чтобы
      # broadcast'ить только тем, кому это реально интересно.
      def peers_for(anon_id)
        relation = Conversation
          .where("peer_a_anon_id = :id OR peer_b_anon_id = :id", id: anon_id)
          .where("ended_at IS NULL OR persistent = TRUE")
          .limit(PRESENCE_PEERS_LIMIT)
          .pluck(:peer_a_anon_id, :peer_b_anon_id)

        relation
          .flatten
          .uniq
          .reject { |id| id == anon_id }
      end
    end
  end
end
