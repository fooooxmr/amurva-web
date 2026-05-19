# frozen_string_literal: true

class Report < ApplicationRecord
  STATUSES = %w[pending reviewed action_taken dismissed].freeze
  REASONS = %w[harassment spam csam_suspect scam underage_self_report other].freeze

  # Reporter_anon_id для системных авто-репортов. Хранится как строка,
  # потому что `reporter_anon_id` — это `string`-колонка (не FK к users):
  # для пользовательских жалоб это ULID, для системных — `"system"`.
  SYSTEM_REPORTER = "system"

  belongs_to :conversation, inverse_of: :reports

  validates :reporter_anon_id, :target_anon_id, :reason, presence: true
  validates :reason, inclusion: { in: REASONS }
  validates :status, inclusion: { in: STATUSES }
  validate :parties_must_differ

  scope :pending,                    -> { where(status: "pending") }
  scope :underage,                   -> { where(reason: "underage_self_report") }
  scope :system_generated,           -> { where(reporter_anon_id: SYSTEM_REPORTER) }

  # Подсветка в админке: underage = критично.
  def critical?
    reason == "underage_self_report"
  end

  private

  def parties_must_differ
    return if reporter_anon_id.blank? || target_anon_id.blank?
    # Системные авто-репорты от имени `"system"` всегда «отличаются»
    # от target'а — параллельная проверка self-report на pseudonym'е
    # тут не нужна.
    return if reporter_anon_id == SYSTEM_REPORTER

    errors.add(:base, "reporter and target must differ") if reporter_anon_id == target_anon_id
  end
end
