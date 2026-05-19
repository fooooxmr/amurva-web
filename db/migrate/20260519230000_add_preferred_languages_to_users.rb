# frozen_string_literal: true

class AddPreferredLanguagesToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :preferred_languages, :jsonb, default: [ "ru" ], null: false
    add_index :users, :preferred_languages, using: :gin
  end
end
