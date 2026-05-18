# frozen_string_literal: true

class FlaggedMessage < ApplicationRecord
  belongs_to :conversation, inverse_of: :flagged_messages

  validates :sender_anon_id, :body_ciphertext, presence: true

  before_validation :stamp_flagged_at, on: :create

  def body
    Anonymity::MessageCipher.decrypt(body_ciphertext)
  end

  private

  def stamp_flagged_at
    self.flagged_at ||= Time.current
  end
end
