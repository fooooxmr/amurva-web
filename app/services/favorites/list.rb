# frozen_string_literal: true

module Favorites
  # Returns an enriched list of favorites for an actor: the peer's public
  # snapshot (mood, bio, interests), their latest conversation, mutual-
  # favorite status и preview ПОСЛЕДНЕГО сообщения (для нового списочного
  # вида в /favorites — пользователь видит, кто что писал, без захода
  # в сам диалог).
  #
  # Поддерживает простую пагинацию `page:` / `per:` (без gem'а — для MVP
  # достаточно LIMIT+OFFSET). Сортировка по «активности»:
  # last_message_at (если был хотя бы один обмен) → иначе created_at.
  class List
    PER_PAGE = 20

    Entry = Struct.new(
      :favorite, :peer, :latest_conversation, :mutual, :common_interests,
      :last_message,
      keyword_init: true
    ) do
      def mutual?
        mutual
      end

      def last_message_preview(max: 100)
        return nil unless last_message

        text = last_message[:body].to_s.tr("\n", " ").strip
        return nil if text.empty?

        text.length > max ? "#{text[0, max - 1]}…" : text
      end

      def last_message_at
        last_message&.dig(:created_at) || favorite.last_message_at || favorite.created_at
      end
    end

    # Result-объект из call: даёт view и пагинацию без необходимости тащить
    # отдельный gem. `entries` — Entry[], `page` — 1-based, `total_pages` —
    # сколько всего страниц.
    PaginatedList = Struct.new(:entries, :page, :per_page, :total_count, keyword_init: true) do
      def empty?
        entries.empty?
      end

      def each(&block)
        entries.each(&block)
      end

      def total_pages
        return 1 if per_page.zero?
        (total_count.to_f / per_page).ceil.clamp(1, Float::INFINITY).to_i
      end

      def first_page?
        page <= 1
      end

      def last_page?
        page >= total_pages
      end
    end

    def initialize(actor_anon_id:, page: 1, per: PER_PAGE)
      @actor_anon_id = actor_anon_id.to_s
      @page = [ page.to_i, 1 ].max
      @per  = [ per.to_i,  1 ].max
    end

    def call
      base = Favorite.alive.where(user_anon_id: @actor_anon_id)
      total = base.count

      favorites = base
                    .order(Arel.sql("COALESCE(last_message_at, created_at) DESC"))
                    .limit(@per)
                    .offset((@page - 1) * @per)

      return PaginatedList.new(entries: [], page: @page, per_page: @per, total_count: total) if favorites.empty?

      peer_ids = favorites.pluck(:peer_anon_id)
      peers = User.where(anon_id: peer_ids).index_by(&:anon_id)
      mutual_set = Favorite.alive
                           .where(user_anon_id: peer_ids, peer_anon_id: @actor_anon_id)
                           .pluck(:user_anon_id)
                           .to_set
      actor = User.find_by(anon_id: @actor_anon_id)
      my_tags = Array(actor&.interest_tags).map(&:to_s)

      convs = latest_conversations_for(peer_ids)
      last_messages_by_conv = last_messages_for(convs.values.compact.map(&:id))

      entries = favorites.map do |fav|
        peer = peers[fav.peer_anon_id]
        conv = convs[fav.peer_anon_id]
        Entry.new(
          favorite: fav,
          peer: peer,
          latest_conversation: conv,
          mutual: mutual_set.include?(fav.peer_anon_id),
          common_interests: peer ? (my_tags & Array(peer.interest_tags).map(&:to_s)) : [],
          last_message: conv ? last_messages_by_conv[conv.id] : nil
        )
      end

      PaginatedList.new(entries: entries, page: @page, per_page: @per, total_count: total)
    end

    private

    def latest_conversations_for(peer_ids)
      return {} if peer_ids.empty?

      # N+1 → 1: один запрос по всем парам, потом группируем по peer.
      convs = Conversation
                .where("(peer_a_anon_id = :me AND peer_b_anon_id IN (:them)) OR " \
                       "(peer_a_anon_id IN (:them) AND peer_b_anon_id = :me)",
                       me: @actor_anon_id, them: peer_ids)
                .order(started_at: :desc)
                .to_a

      result = {}
      convs.each do |c|
        peer = c.peer_for(@actor_anon_id)
        # Берём первую (самую свежую), остальное игнорим.
        result[peer] ||= c
      end
      result
    end

    def last_messages_for(conversation_ids)
      return {} if conversation_ids.empty?

      # Берём последнее НЕ скрытое для меня и НЕ протухшее сообщение для
      # каждого conversation_id. Используем PostgreSQL DISTINCT ON.
      rows = PersistentMessage
               .for_viewer(@actor_anon_id)
               .not_expired
               .where(conversation_id: conversation_ids)
               .select("DISTINCT ON (conversation_id) conversation_id, id, sender_anon_id, body_ciphertext, created_at, kind")
               .order(Arel.sql("conversation_id, created_at DESC"))

      rows.each_with_object({}) do |msg, hash|
        # Дешифруем тут (а не лениво в view) — это один проход на 20 эл-в,
        # дешевле, чем держать AR-объект с lazy-load.
        plain = msg.body_ciphertext.present? ? Anonymity::MessageCipher.decrypt(msg.body_ciphertext) : nil
        hash[msg.conversation_id] = {
          sender_anon_id: msg.sender_anon_id,
          body: plain,
          created_at: msg.created_at,
          kind: msg.kind
        }
      end
    end
  end
end
