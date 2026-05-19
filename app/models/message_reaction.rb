# frozen_string_literal: true

# Реакция (emoji) на конкретное сообщение, адресуется через `mid`
# (ULID, общий для Redis-payload'ов и PersistentMessage.mid).
#
# Сам список разрешённых emoji мы намеренно сузили до 6 штук —
# для UI это компактный пикер, для модерации это управляемый набор
# (нет «обходных» оскорбительных smiley'ев).
class MessageReaction < ApplicationRecord
  self.primary_key = :id

  EMOJIS = %w[👍 ❤️ 😂 🔥 😢 🙏].freeze

  before_validation :ensure_id

  validates :mid, :anon_id, :conversation_id, presence: true
  validates :emoji, inclusion: { in: EMOJIS }
  validates :mid, uniqueness: { scope: %i[anon_id emoji] }

  scope :for_mid, ->(mid) { where(mid: mid) }
  scope :for_mids, ->(mids) { where(mid: Array(mids)) }

  # @return [Hash<String, Array<Hash{anon_id, emoji}>>]
  # tally [{ mid => { emoji => count }}]: для рендера всех реакций
  # на пачке сообщений за один проход.
  def self.tally_for_mids(mids)
    return {} if Array(mids).empty?

    grouped = where(mid: mids).group(:mid, :emoji).count
    result = Hash.new { |h, k| h[k] = Hash.new(0) }
    grouped.each do |(mid, emoji), count|
      result[mid][emoji] = count
    end
    result
  end

  private

  def ensure_id
    self.id ||= ULID.generate
  end
end
