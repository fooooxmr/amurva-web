# frozen_string_literal: true

module Messages
  # Durable, encrypted message store for pairs with a mutual favorite.
  # Mirrors the API of `Messages::Store` so the controller layer can treat
  # both stores uniformly. See ADR-0013 and
  # docs/specs/20260519-e5-v2-deep-redesign.md.
  class PersistentStore
    def initialize(conversation_id)
      @conversation_id = conversation_id
    end

    # Records a new persistent message. Plaintext is encrypted at the model
    # layer via `Anonymity::MessageCipher`. Принимает опциональный `mid`
    # (ULID) — если задан, мы сохраняем его в PersistentMessage#mid,
    # чтобы клиент мог адресовать одну и ту же запись и в эфемерном
    # (Redis), и в долгоживущем (PG) режиме одним id'ом.
    def append(sender_anon_id:, body:, expires_at: nil, mid: nil, reply_to: nil)
      PersistentMessage.create!(
        conversation_id: @conversation_id,
        sender_anon_id: sender_anon_id,
        body: body,
        kind: "text",
        expires_at: expires_at,
        mid: mid,
        reply_to_mid: reply_to&.dig(:mid),
        reply_to_sender: reply_to&.dig(:sender),
        reply_to_preview: reply_to&.dig(:preview)
      )
    end

    # Returns the messages a given participant is allowed to see, in
    # chronological order. Hidden-for-me и истёкшие записи исключаются.
    # Soft-delete («delete for all») оставляет строку: контент пустеет,
    # `:deleted` флаг подсвечивает placeholder во view. Это позволяет
    # reply-quote'ам не терять якорь на удалённое сообщение.
    def recent_for(anon_id, limit: 200)
      PersistentMessage
        .where(conversation_id: @conversation_id)
        .where("NOT (hidden_for @> ?::jsonb)", [ anon_id ].to_json)
        .not_expired
        .order(:created_at)
        .limit(limit)
        .map { |m| serialize(m) }
    end

    # Imports recent Redis messages into the persistent store. Called once
    # at the moment two users become mutual favorites so they don't lose
    # the start of the conversation. Idempotent: skips messages we've
    # already persisted (matched by sender + body + created_at second).
    def backfill_from_redis(redis_messages)
      redis_messages.each do |msg|
        next if msg[:body].to_s.strip.empty?

        created_at = parse_at(msg[:at])
        next if duplicate?(sender: msg[:sender], body: msg[:body], created_at: created_at)

        PersistentMessage.create!(
          conversation_id: @conversation_id,
          sender_anon_id: msg[:sender],
          body: msg[:body],
          kind: "text",
          created_at: created_at,
          mid: msg[:id]
        )
      end
    end

    private

    def serialize(message)
      data = {
        id: message.mid || message.id,
        sender: message.sender_anon_id,
        body: message.deleted_at.present? ? "" : message.body,
        at: message.created_at.iso8601
      }
      data[:deleted] = true if message.deleted_at.present?
      data[:edited]  = true if message.edited_at.present?
      data[:edited_at] = message.edited_at if message.edited_at.present?
      if message.reply_to_mid.present?
        data[:reply_to] = {
          mid: message.reply_to_mid,
          sender: message.reply_to_sender,
          preview: message.reply_to_preview
        }
      end
      data
    end

    def parse_at(raw)
      Time.iso8601(raw.to_s)
    rescue ArgumentError, TypeError
      Time.current
    end

    # NOTE: `MessageCipher` is non-deterministic (IV inside ciphertext),
    # so we can't dedupe on body. Sender + second-level timestamp is a
    # good-enough heuristic for a one-shot backfill.
    def duplicate?(sender:, body:, created_at:)
      _ = body
      PersistentMessage
        .where(conversation_id: @conversation_id, sender_anon_id: sender)
        .where(created_at: (created_at - 1.second)..(created_at + 1.second))
        .exists?
    end
  end
end
