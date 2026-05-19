# frozen_string_literal: true

# Encrypted, durable message store for pairs with a mutual favorite.
# Bodies live as `body_ciphertext`; plaintext is exposed via #body only
# at read-time. See ADR-0013 for the privacy policy and spec.
class PersistentMessage < ApplicationRecord
  self.primary_key = "id"

  KINDS = %w[text system].freeze

  belongs_to :conversation, inverse_of: :persistent_messages

  scope :visible, -> { where(deleted_at: nil) }
  scope :not_expired, -> { where("expires_at IS NULL OR expires_at > ?", Time.current) }
  scope :for_viewer, ->(anon_id) {
    visible.where("NOT (hidden_for @> ?::jsonb)", [ anon_id ].to_json)
  }
  scope :recent, ->(limit = 200) { order(:created_at).limit(limit) }

  before_validation :assign_id, on: :create

  validates :id, presence: true, uniqueness: true, format: { with: User::ULID_FORMAT }, on: :create
  validates :sender_anon_id, presence: true
  # После «delete for all» (E11.3) `body_ciphertext` обнуляется,
  # сама строка остаётся как placeholder + якорь для reply-quote'ов.
  validates :body_ciphertext, presence: true, unless: -> { deleted_at.present? }
  validates :kind, inclusion: { in: KINDS }

  def body
    return @decrypted_body if defined?(@decrypted_body)

    @decrypted_body = body_ciphertext.present? ? Anonymity::MessageCipher.decrypt(body_ciphertext) : nil
  end

  def body=(plain)
    self.body_ciphertext = plain.present? ? Anonymity::MessageCipher.encrypt(plain) : nil
    @decrypted_body = plain
  end

  def hidden_for?(anon_id)
    Array(hidden_for).include?(anon_id)
  end

  def hide_for(anon_id)
    return if hidden_for?(anon_id)

    self.hidden_for = Array(hidden_for) + [ anon_id ]
  end

  private

  def assign_id
    self.id = ULID.generate if id.blank?
  end
end
