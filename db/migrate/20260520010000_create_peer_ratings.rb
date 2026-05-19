# frozen_string_literal: true

# Post-chat peer rating: после завершения разговора пользователь
# (опционально) выбирает теги о собеседнике, которые накапливаются
# как репутационный сигнал.
#
# Сохраняем `rater_anon_id` + `target_anon_id` как строки (не FK),
# потому что:
#   1. По проекту мы оперируем anon_id'ами как первичными ключами
#      identity-слоя (User.anon_id — уникальный).
#   2. Анонимы могут «исчезать» (DSR-delete) — soft-FK не должен
#      сломать historical records.
#
# Уникальный индекс (rater, target, conversation) гарантирует, что
# один пользователь может поставить только один rating за один чат.
class CreatePeerRatings < ActiveRecord::Migration[8.0]
  def change
    create_table :peer_ratings, id: :string do |t|
      t.string :rater_anon_id,  null: false, limit: 26
      t.string :target_anon_id, null: false, limit: 26
      t.string :conversation_id, null: false, limit: 26
      t.string :sentiment, null: false, limit: 16     # positive | negative | neutral
      t.jsonb  :tags, null: false, default: []

      t.timestamps
    end

    add_index :peer_ratings, %i[rater_anon_id target_anon_id conversation_id],
              unique: true, name: "idx_peer_ratings_unique"
    add_index :peer_ratings, :target_anon_id
    add_index :peer_ratings, :tags, using: :gin
  end
end
