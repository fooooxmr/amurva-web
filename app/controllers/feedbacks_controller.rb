# frozen_string_literal: true

# Публичная форма обратной связи. Без аутентификации, без
# модерации — рассчитываем, что админка разберёт. Привязка к
# `anon_id` опциональна: если у юзера есть cookie, ставим его
# в `author_anon_id`, чтобы админ смог потом найти автора в
# /admin/users. Но без cookie тоже можно отправить (анонимно).
class FeedbacksController < ApplicationController
  def new
    @feedback = Feedback.new(kind: "wish")
  end

  def create
    @feedback = Feedback.new(feedback_params.merge(author_anon_id: anon_id))

    if @feedback.save
      redirect_to new_feedback_path, notice: I18n.t("feedbacks.flash.success")
    else
      flash.now[:alert] = I18n.t("feedbacks.flash.error")
      render :new, status: :unprocessable_content
    end
  end

  private

  def feedback_params
    params.require(:feedback).permit(:kind, :body)
  end
end
