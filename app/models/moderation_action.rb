# frozen_string_literal: true

class ModerationAction < ApplicationRecord
  validates :target_anon_id, :actor_type, :action, presence: true
end
