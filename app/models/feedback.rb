# frozen_string_literal: true

class Feedback < ApplicationRecord
  KINDS = %w[wish bug idea other].freeze
  BODY_MIN = 5
  BODY_MAX = 2000

  validates :kind, inclusion: { in: KINDS }
  validates :body, presence: true, length: { minimum: BODY_MIN, maximum: BODY_MAX }

  scope :pending,  -> { where(resolved_at: nil).order(created_at: :desc) }
  scope :resolved, -> { where.not(resolved_at: nil).order(resolved_at: :desc) }

  def pending?
    resolved_at.nil?
  end

  def mark_resolved!(admin_user:, note: nil)
    update!(
      resolved_at: Time.current,
      resolved_by_admin_id: admin_user&.id&.to_s,
      admin_note: note.presence
    )
  end
end
