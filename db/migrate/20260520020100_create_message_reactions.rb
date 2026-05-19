# frozen_string_literal: true

# Реакции на сообщения. Хранятся в PG для persistent-чатов
# (mutual favorites) — там mid → PersistentMessage.mid. Для
# эфемерных чатов реакции живут в Redis с тем же TTL, что и сами
# сообщения (см. `Messages::ReactionsStore`).
#
# Уникальный индекс (mid, anon_id, emoji): один пользователь может
# поставить одну и ту же реакцию один раз. Несколько разных emoji
# от того же юзера — пожалуйста.
class CreateMessageReactions < ActiveRecord::Migration[8.0]
  def change
    create_table :message_reactions, id: :string do |t|
      t.string :mid,      null: false, limit: 26
      t.string :anon_id,  null: false, limit: 26
      t.string :emoji,    null: false, limit: 16
      t.string :conversation_id, null: false, limit: 26

      t.timestamps
    end

    add_index :message_reactions, %i[mid anon_id emoji], unique: true,
              name: "idx_reactions_unique"
    add_index :message_reactions, :mid
    add_index :message_reactions, :conversation_id
  end
end
