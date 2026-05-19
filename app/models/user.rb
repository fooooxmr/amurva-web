# frozen_string_literal: true

class User < ApplicationRecord
  MOODS = %w[talk argue quiet sad flirt].freeze
  ULID_FORMAT = /\A[0-7][0-9A-HJKMNP-TV-Z]{25}\z/i.freeze

  BIO_MAX = 280

  has_many :favorites, primary_key: :anon_id, foreign_key: :user_anon_id,
                       inverse_of: :user, dependent: :destroy

  validates :anon_id, presence: true, uniqueness: true
  validates :nickname, presence: true
  validates :nickname_seed, presence: true
  validates :locale, presence: true
  validates :mood, inclusion: { in: MOODS }, allow_blank: true
  validates :bio, length: { maximum: BIO_MAX }, allow_blank: true
  validate :interest_tags_are_strings

  def age_confirmed?
    age_confirmed && age_confirmed_at.present?
  end

  def banned?
    banned_until.present? && banned_until > Time.current
  end

  private

  def interest_tags_are_strings
    return if interest_tags.blank?

    unless interest_tags.is_a?(Array) && interest_tags.all? { |x| x.is_a?(String) }
      errors.add(:interest_tags, :invalid)
    end
  end
end
