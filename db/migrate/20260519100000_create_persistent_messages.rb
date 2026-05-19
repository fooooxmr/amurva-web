# frozen_string_literal: true

# Persistent message store for pairs with a mutual favorite (ADR-0013).
# Bodies are encrypted at rest via `Anonymity::MessageCipher`. Non-mutual
# chats keep using Redis with TTL 1h/24h.
class CreatePersistentMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :persistent_messages, id: :string, primary_key: :id do |t|
      t.string  :conversation_id, null: false, limit: 26
      t.string  :sender_anon_id, null: false
      t.text    :body_ciphertext, null: false
      t.string  :kind, null: false, default: "text"
      t.datetime :expires_at
      t.datetime :deleted_at
      t.jsonb :hidden_for, null: false, default: []
      t.datetime :edited_at
      t.datetime :created_at, null: false
    end

    add_index :persistent_messages, %i[conversation_id created_at]
    add_index :persistent_messages, :sender_anon_id
    add_index :persistent_messages, :expires_at, where: "expires_at IS NOT NULL"

    add_foreign_key :persistent_messages, :conversations

    add_column :conversations, :persistent, :boolean, default: false, null: false
    add_column :conversations, :self_destruct_seconds, :integer
    add_index :conversations, :persistent, where: "persistent = true"
  end
end
