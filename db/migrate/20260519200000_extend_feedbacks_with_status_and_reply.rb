# frozen_string_literal: true

# Чтобы пользователь знал, что его пожелание не пропало в чёрной
# дыре «админка → silence», а админ мог ответить публично — расширяем
# feedback'и: status-pipeline + публичный ответ + public token для
# безопасной (без логина) ссылки на свой тикет.
class ExtendFeedbacksWithStatusAndReply < ActiveRecord::Migration[8.1]
  def change
    change_table :feedbacks, bulk: true do |t|
      t.string :status, null: false, default: "open" # open | in_progress | resolved | dismissed
      t.string :public_token # unique, формируется в before_create
      t.text :admin_reply
      t.datetime :admin_replied_at
      t.string :admin_replied_by_id
    end

    add_index :feedbacks, :status
    add_index :feedbacks, :public_token, unique: true
  end
end
