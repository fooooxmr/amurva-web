# frozen_string_literal: true

class CreateModerationActions < ActiveRecord::Migration[8.1]
  def change
    create_table :moderation_actions do |t|
      t.string :target_anon_id, null: false
      t.string :actor_type, null: false
      t.string :action, null: false
      t.text :reason
      t.jsonb :metadata, null: false, default: {}

      t.timestamps
    end

    add_index :moderation_actions, :target_anon_id
  end
end
