# frozen_string_literal: true

class Favorite < ApplicationRecord
  belongs_to :user, primary_key: :anon_id, foreign_key: :user_anon_id, inverse_of: :favorites

  validates :user_anon_id, :peer_anon_id, presence: true
  validates :slot, presence: true, inclusion: { in: 1..3 }, uniqueness: { scope: :user_anon_id }
  validate :user_and_peer_must_differ

  private

  def user_and_peer_must_differ
    return if user_anon_id.blank? || peer_anon_id.blank?

    errors.add(:base, "user and peer must differ") if user_anon_id == peer_anon_id
  end
end
