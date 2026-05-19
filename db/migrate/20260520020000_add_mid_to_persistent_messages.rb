# frozen_string_literal: true

# Adds a stable, client-addressable message id (`mid`) to PersistentMessage.
#
# Why a separate `mid` instead of using the existing UUID `id`?
#
# Ephemeral messages live in Redis (`Messages::Store`) and have no DB row
# until two users become mutual favorites (then they get back-filled into
# PG). To make reactions / replies / edits / deletes work across the
# Redis-then-PG handoff, we need ONE id space that is valid in both:
#
#   - Generated at message-send time (in `Messages::Send`).
#   - Echoed back over ActionCable so the client can store it.
#   - Preserved verbatim during the Redis → PG backfill.
#
# We use ULID for compactness, lexicographic time-order and friendliness
# in JSON/URLs. Unique partial index allows NULLs during a brief migration
# transition window for legacy rows; new code always populates `mid`.
class AddMidToPersistentMessages < ActiveRecord::Migration[8.0]
  def change
    add_column :persistent_messages, :mid, :string, limit: 26
    add_index :persistent_messages, :mid, unique: true, where: "mid IS NOT NULL"
  end
end
