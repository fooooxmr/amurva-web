# frozen_string_literal: true

class CreateFeedbacks < ActiveRecord::Migration[8.1]
  # Чат развивается вместе с пользователями: они присылают
  # пожелания, идеи и баги через форму «Почувствуй себя
  # причастным», а админка обрабатывает.
  def change
    create_table :feedbacks do |t|
      t.string :kind, null: false # wish | bug | idea | other
      t.text :body, null: false
      t.string :author_anon_id # nullable, чтобы анонимный фидбек был возможен
      t.datetime :resolved_at
      t.string :resolved_by_admin_id
      t.text :admin_note
      t.timestamps
    end

    add_index :feedbacks, :kind
    add_index :feedbacks, :created_at
    add_index :feedbacks, :resolved_at
    add_index :feedbacks, :author_anon_id
  end
end
