# frozen_string_literal: true

class AddProfileFieldsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :nickname, :string
    add_column :users, :mood, :string
    add_column :users, :interest_tags, :jsonb, null: false, default: []

    reversible do |dir|
      dir.up do
        execute <<~SQL.squish
          UPDATE users
          SET nickname = 'Guest-' || nickname_seed::text
          WHERE nickname IS NULL
        SQL
      end
    end

    change_column_null :users, :nickname, false
  end
end
