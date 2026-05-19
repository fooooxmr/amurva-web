# frozen_string_literal: true

class SimplifyFavorites < ActiveRecord::Migration[8.1]
  def change
    change_column_null :favorites, :slot, true

    remove_index :favorites, name: :index_favorites_on_user_anon_id_and_slot

    add_column :favorites, :removed_at, :datetime
    add_column :favorites, :last_message_at, :datetime

    add_index :favorites, %i[user_anon_id peer_anon_id], unique: true,
                                                       where: "removed_at IS NULL",
                                                       name: :index_favorites_on_pair_alive
  end
end
