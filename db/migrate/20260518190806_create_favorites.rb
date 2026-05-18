# frozen_string_literal: true

class CreateFavorites < ActiveRecord::Migration[8.1]
  def change
    create_table :favorites do |t|
      t.string :user_anon_id, null: false
      t.string :peer_anon_id, null: false
      t.integer :slot, null: false

      t.timestamps
    end

    add_index :favorites, %i[user_anon_id slot], unique: true
    add_index :favorites, :peer_anon_id
  end
end
