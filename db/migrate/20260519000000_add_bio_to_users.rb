# frozen_string_literal: true

class AddBioToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :bio, :string, limit: 280
  end
end
