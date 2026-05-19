# frozen_string_literal: true

class Favorite < ApplicationRecord
  belongs_to :user, primary_key: :anon_id, foreign_key: :user_anon_id, inverse_of: :favorites

  validates :user_anon_id, :peer_anon_id, presence: true
  validate :user_and_peer_must_differ
  validates :user_anon_id, uniqueness: {
    scope: :peer_anon_id,
    conditions: -> { where(removed_at: nil) },
    message: :taken
  }

  scope :alive, -> { where(removed_at: nil) }
  scope :for_actor, ->(anon_id) { alive.where(user_anon_id: anon_id) }

  def alive?
    removed_at.nil?
  end

  def soft_destroy!
    update!(removed_at: Time.current) if alive?
  end

  private

  def user_and_peer_must_differ
    return if user_anon_id.blank? || peer_anon_id.blank?

    errors.add(:base, "user and peer must differ") if user_anon_id == peer_anon_id
  end
end
