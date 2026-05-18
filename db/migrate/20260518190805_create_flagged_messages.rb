# frozen_string_literal: true

class CreateFlaggedMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :flagged_messages do |t|
      t.references :conversation, type: :string, null: false, foreign_key: true, index: true
      t.string :sender_anon_id, null: false
      t.text :body_ciphertext, null: false
      t.datetime :flagged_at
      t.string :reason

      t.timestamps
    end

    add_index :flagged_messages, :sender_anon_id
  end
end
