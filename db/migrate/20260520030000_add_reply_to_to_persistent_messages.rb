# frozen_string_literal: true

# E11.2 — reply-to. Сообщение может ссылаться на ULID другого
# сообщения (`reply_to_mid`) и хранить «снимок» его превью (укороченный
# текст + sender) на момент создания. Снимок намеренно денормализован,
# чтобы reply-quote не разваливалось, если оригинал позже удалят
# (edit/delete — следующая итерация E11).
class AddReplyToToPersistentMessages < ActiveRecord::Migration[8.0]
  def change
    add_column :persistent_messages, :reply_to_mid,     :string,  limit: 26
    add_column :persistent_messages, :reply_to_sender,  :string,  limit: 26
    add_column :persistent_messages, :reply_to_preview, :text
    add_index  :persistent_messages, :reply_to_mid
  end
end
