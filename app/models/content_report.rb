# frozen_string_literal: true

class ContentReport < ApplicationRecord
  self.primary_key = :public_id

  CATEGORIES = %w[csam terrorism hate harassment dmca privacy other].freeze
  STATUSES   = %w[received in_review actioned dismissed].freeze

  before_validation :assign_public_id, on: :create

  validates :public_id, presence: true, uniqueness: true
  validates :category, presence: true, inclusion: { in: CATEGORIES }
  validates :description, presence: true, length: { minimum: 10, maximum: 5_000 }
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :good_faith, acceptance: true, on: :create

  def display_id
    public_id
  end

  private

  def assign_public_id
    self.public_id ||= "REP-#{ULID.generate}"
  end
end
