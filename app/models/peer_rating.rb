# frozen_string_literal: true

# Опциональный отзыв пользователя о собеседнике после чата.
# Состоит из одного бинарного сентимента (positive / neutral / negative)
# и набора тегов (warm, deep, boring, etc.).
#
# Используется на двух уровнях:
#   1. Матчинг: пары с похожими «карточками отзывов» (e.g. оба «тёплые»)
#      получают приоритет в очереди (будущая итерация).
#   2. Self-awareness: пользователь может видеть свой агрегированный
#      tag-cloud в профиле (только сам — другие не видят).
#
# Анонимность: rater_anon_id и target_anon_id — opaque ULID'ы.
# Один rater может поставить один rating за один чат (уникальный
# индекс). Без редактирования: подал — финально.
class PeerRating < ApplicationRecord
  self.primary_key = :id

  SENTIMENTS = %w[positive neutral negative].freeze
  TAGS = %w[
    warm deep funny attentive
    boring shallow stressful pushy
  ].freeze

  # Сохраняем как ULID — единый формат identity для всего домена.
  before_validation :ensure_id

  validates :id, :rater_anon_id, :target_anon_id, :conversation_id, presence: true
  validates :sentiment, inclusion: { in: SENTIMENTS }
  validate :tags_must_be_known
  validate :rater_differs_from_target

  scope :for_target, ->(anon_id) { where(target_anon_id: anon_id) }

  def self.aggregate_tags_for(target_anon_id)
    for_target(target_anon_id)
      .pluck(:tags)
      .flatten
      .tally
      .sort_by { |_tag, count| -count }
      .to_h
  end

  private

  def ensure_id
    self.id ||= ULID.generate
  end

  def tags_must_be_known
    return if Array(tags).empty?

    unknown = Array(tags) - TAGS
    errors.add(:tags, "unknown: #{unknown.join(',')}") if unknown.any?
  end

  def rater_differs_from_target
    return if rater_anon_id.blank? || target_anon_id.blank?

    errors.add(:base, "rater must differ from target") if rater_anon_id == target_anon_id
  end
end
