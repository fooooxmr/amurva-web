# frozen_string_literal: true

class DsrRequest < ApplicationRecord
  self.primary_key = :public_id

  REQUEST_TYPES = %w[access erasure portability restriction objection other].freeze
  JURISDICTIONS = %w[eu uk ru by us_ca br other].freeze
  STATUSES      = %w[received acknowledged in_progress completed rejected].freeze

  # Statutory response windows. We use the strictest interpretation —
  # business-day vs calendar-day distinctions are smoothed into calendar days
  # for tracking; the actual reply may be earlier.
  DEADLINE_DAYS = {
    "eu"    => 30,  # GDPR Art. 12(3) — without undue delay, in any case within 1 month
    "uk"    => 30,  # UK GDPR same
    "ru"    => 14,  # FZ-152 ст. 14 — 10 рабочих дней; добавим 4 буфера
    "by"    => 15,  # №99-З ст. 22 — 15 календарных дней
    "us_ca" => 45,  # CCPA §1798.130 — 45 дней
    "br"    => 15,  # LGPD Art. 19 — 15 дней
    "other" => 30
  }.freeze

  before_validation :assign_public_id, on: :create
  before_validation :assign_deadline,  on: :create

  validates :public_id, presence: true, uniqueness: true
  validates :request_type, presence: true, inclusion: { in: REQUEST_TYPES }
  validates :jurisdiction, presence: true, inclusion: { in: JURISDICTIONS }
  validates :description, presence: true, length: { minimum: 5, maximum: 5_000 }
  validates :contact_email, presence: true,
                            format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :status, presence: true, inclusion: { in: STATUSES }

  scope :due_in, ->(window) { where(deadline_at: ..window.from_now) }
  scope :overdue, -> { where("deadline_at < ?", Time.current).where.not(status: %w[completed rejected]) }

  def days_until_deadline
    return nil unless deadline_at

    ((deadline_at - Time.current) / 1.day).ceil
  end

  private

  def assign_public_id
    self.public_id ||= "DSR-#{ULID.generate}"
  end

  def assign_deadline
    days = DEADLINE_DAYS[jurisdiction] || DEADLINE_DAYS["other"]
    self.deadline_at ||= days.days.from_now
  end
end
