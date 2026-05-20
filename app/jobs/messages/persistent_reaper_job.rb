# frozen_string_literal: true

module Messages
  # Cron-driven reaper for self-destructing persistent messages. Removes
  # bodies (sets `body_ciphertext` to NULL + `deleted_at` to now) for any
  # `PersistentMessage` whose `expires_at` has passed. We intentionally
  # do *not* hard-delete the row: keeping the shell lets reply-quotes
  # still render a «deleted» placeholder and preserves causal anchors
  # for moderation review of pre-expiry context (`Reports#show`).
  #
  # Runs hourly via Solid Queue cron (see `config/recurring.yml`) but is
  # also safe to invoke manually from a rake task or rails runner. The
  # job is **idempotent** — already-reaped rows are skipped via the
  # `deleted_at IS NULL` predicate.
  #
  # See ADR-0013 (persistent history for mutual favorites) and
  # docs/specs/20260519-e5-v2-deep-redesign.md §Reaper.
  class PersistentReaperJob < ApplicationJob
    queue_as :default

    BATCH = 500

    def perform(now: Time.current)
      reaped = 0

      PersistentMessage
        .where("expires_at IS NOT NULL AND expires_at <= ?", now)
        .where(deleted_at: nil)
        .in_batches(of: BATCH) do |batch|
          # `persistent_messages` намеренно не имеет `updated_at` — это
          # write-once-then-reap таблица. Поэтому обновляем только нужные
          # столбцы (body_ciphertext + deleted_at) и не трогаем audit-meta.
          reaped += batch.update_all(
            body_ciphertext: nil,
            deleted_at: now
          )
        end

      Rails.logger.info(
        event: "persistent_reaper.run",
        reaped: reaped,
        at: now.iso8601
      )
      reaped
    end
  end
end
