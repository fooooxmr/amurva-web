# frozen_string_literal: true

class CreateReports < ActiveRecord::Migration[8.1]
  def change
    create_table :reports do |t|
      t.references :conversation, type: :string, null: false, foreign_key: true, index: true
      t.string :reporter_anon_id, null: false
      t.string :target_anon_id, null: false
      t.string :reason, null: false
      t.string :status, null: false, default: "pending"
      t.datetime :reviewed_at
      t.string :action_taken

      t.timestamps
    end

    add_index :reports, :reporter_anon_id
    add_index :reports, :target_anon_id
    add_index :reports, :status
  end
end
