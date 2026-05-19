# frozen_string_literal: true

class Conversation < ApplicationRecord
  self.primary_key = "id"

  MOODS = %w[talk argue quiet sad flirt].freeze
  REVEAL_STATES = %w[anon alias favorite].freeze
  # `promoted` — особенный «мирный» конец активной сессии: оба
  # участника добавили друг друга в избранное, и переписка переехала
  # в постоянную папку. См. `Favorites::PromoteToPersistent`.
  END_REASONS = %w[ended reported banned timeout expired promoted].freeze

  has_many :reports, inverse_of: :conversation, dependent: :destroy
  has_many :flagged_messages, inverse_of: :conversation, dependent: :destroy
  has_many :persistent_messages, inverse_of: :conversation, dependent: :destroy

  scope :active, -> { where(ended_at: nil) }
  scope :for_peer, ->(anon_id) {
    where("peer_a_anon_id = :id OR peer_b_anon_id = :id", id: anon_id)
  }
  scope :active_for, ->(anon_id) { active.for_peer(anon_id) }
  scope :persistent_only, -> { where(persistent: true) }

  def peer_for(anon_id)
    peer_a_anon_id == anon_id ? peer_b_anon_id : peer_a_anon_id
  end

  def participant?(anon_id)
    [ peer_a_anon_id, peer_b_anon_id ].include?(anon_id)
  end

  before_validation :assign_id, on: :create

  validates :id, presence: true, uniqueness: true, format: { with: User::ULID_FORMAT }, on: :create
  validates :peer_a_anon_id, :peer_b_anon_id, :mood, presence: true
  validates :mood, inclusion: { in: MOODS }
  validates :reveal_state, inclusion: { in: REVEAL_STATES }
  validates :end_reason, inclusion: { in: END_REASONS }, allow_nil: true
  validate :peers_must_differ

  private

  def assign_id
    self.id = ULID.generate if id.blank?
  end

  def peers_must_differ
    return if peer_a_anon_id.blank? || peer_b_anon_id.blank?

    errors.add(:base, "peers must be different users") if peer_a_anon_id == peer_b_anon_id
  end
end
