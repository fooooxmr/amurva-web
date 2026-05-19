# frozen_string_literal: true

class Feedback < ApplicationRecord
  # `quote_suggestion` — отдельный kind, чтобы редактор подсказок-цитат
  # (`config/locales/quotes.ru.yml`) знал, где искать пользовательские
  # предложения. См. AdminFeedbacksController#update — admin может
  # одобрить и затем добавить строку в локаль вручную.
  KINDS = %w[wish bug idea quote_suggestion other].freeze

  # Цикл жизни: open → in_progress → (resolved | dismissed).
  # Старые записи (где status был NULL) мигрируют в "open" через
  # default — миграция сохраняет совместимость.
  STATUSES = %w[open in_progress resolved dismissed].freeze

  BODY_MIN = 5
  BODY_MAX = 2000

  before_create :ensure_public_token!

  validates :kind,   inclusion: { in: KINDS }
  validates :status, inclusion: { in: STATUSES }
  validates :body,   presence: true, length: { minimum: BODY_MIN, maximum: BODY_MAX }
  validates :public_token, presence: true, uniqueness: true, on: :update

  scope :pending,  -> { where(resolved_at: nil).order(created_at: :desc) }
  scope :resolved, -> { where.not(resolved_at: nil).order(resolved_at: :desc) }

  def pending?
    resolved_at.nil?
  end

  # Закрыть тикет. Не трогает admin_reply — reply пишется отдельным
  # шагом (action_kind=reply) до того, как админ нажмёт «resolve».
  def mark_resolved!(admin_user:, note: nil, status: "resolved")
    update!(
      status: status,
      resolved_at: Time.current,
      resolved_by_admin_id: admin_user&.id&.to_s,
      admin_note: note.presence
    )
  end

  def reply_from_admin!(admin_user:, body:, new_status: nil)
    update!(
      admin_reply: body.to_s.strip,
      admin_replied_at: Time.current,
      admin_replied_by_id: admin_user&.id&.to_s,
      status: STATUSES.include?(new_status) ? new_status : status
    )
  end

  # Намеренно НЕ переопределяем to_param: admin-routes используют
  # `Feedback.find(params[:id])`, и если to_param возвращает токен,
  # `admin_feedback_path(fb)` ломается. Публичная страница работает
  # явно через `public_feedback_path(fb.public_token)`.

  private

  def ensure_public_token!
    return if public_token.present?

    # 24 символа base36 ~125 бит энтропии. URL-safe, без коллизий
    # ловится unique index'ом + on:update validation.
    self.public_token = loop do
      candidate = SecureRandom.alphanumeric(24).downcase
      break candidate unless self.class.exists?(public_token: candidate)
    end
    self.status ||= "open"
  end
end
