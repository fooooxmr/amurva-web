# frozen_string_literal: true

class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :anon_id, null: false
      t.integer :nickname_seed, null: false
      t.string :fingerprint_hash
      t.boolean :age_confirmed, null: false, default: false
      t.datetime :age_confirmed_at
      t.integer :reputation_score, null: false, default: 50
      t.integer :abuse_score, null: false, default: 0
      t.string :locale, null: false, default: "ru"
      t.datetime :banned_until

      t.timestamps
    end

    add_index :users, :anon_id, unique: true
  end
end
