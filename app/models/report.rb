# frozen_string_literal: true

class Report < ApplicationRecord
  STATUSES = %w[pending reviewed action_taken dismissed].freeze
  REASONS = %w[harassment spam csam_suspect scam other].freeze

  belongs_to :conversation, inverse_of: :reports

  validates :reporter_anon_id, :target_anon_id, :reason, presence: true
  validates :reason, inclusion: { in: REASONS }
  validates :status, inclusion: { in: STATUSES }
  validate :parties_must_differ

  private

  def parties_must_differ
    return if reporter_anon_id.blank? || target_anon_id.blank?

    errors.add(:base, "reporter and target must differ") if reporter_anon_id == target_anon_id
  end
end
