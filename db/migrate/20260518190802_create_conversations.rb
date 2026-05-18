# frozen_string_literal: true

class CreateConversations < ActiveRecord::Migration[8.1]
  def change
    create_table :conversations, id: false do |t|
      t.string :id, null: false, primary_key: true
      t.string :peer_a_anon_id, null: false
      t.string :peer_b_anon_id, null: false
      t.string :mood, null: false
      t.datetime :started_at
      t.datetime :ended_at
      t.string :end_reason
      t.string :reveal_state, null: false, default: "anon"
      t.boolean :flagged, null: false, default: false

      t.timestamps
    end

    add_index :conversations, :peer_a_anon_id
    add_index :conversations, :peer_b_anon_id
  end
end
