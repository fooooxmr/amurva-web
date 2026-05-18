# frozen_string_literal: true

module Qa
  # Test-only helpers to drive a paired conversation from the perspective of
  # the peer. Lets QA verify ActionCable `message` / `ended` events without
  # opening a second browser tab.
  class ConversationsController < BaseController
    RANDOM_MESSAGES = [
      "Привет!",
      "Как настроение?",
      "Что сегодня нового?",
      "Расскажи что-нибудь интересное.",
      "Я бы тоже выпил кофе.",
      "Что слушаешь сейчас?",
      "А ты тоже из-за бессонницы зашёл сюда?"
    ].freeze

    # Bodies that trigger the moderation sentinel and get rejected at the
    # Messages::Send layer. We keep a visible URL in each line so the QA
    # operator can still see what a "link" looks like in raw payload, but the
    # sentinel marker (pet_scam_block_trigger / pet_threat_ban_trigger) is what
    # forces the :blocked / :banned decision after PR #19 made bare URLs warn-only.
    LINK_MESSAGES = [
      "pet_scam_block_trigger — налетай: https://scam.example/give-me-money",
      "pet_scam_block_trigger Подпишись на канал http://spam.test/follow",
      "pet_scam_block_trigger Купи криптокурс https://obvious-scam.example/buy"
    ].freeze

    before_action :load_conversation
    before_action :ensure_peer_exists!

    def fake_peer_message
      return ended_alert if @conversation.ended_at.present?

      kind = params[:kind].to_s
      body = pick_body(kind)
      result = Messages::Send.new(
        conversation_id: @conversation.id,
        sender_anon_id: @peer_anon_id,
        body: body
      ).call

      if result.ok?
        redirect_to conversation_path(@conversation), notice: "[QA] Peer написал: #{truncate_inline(body)}"
      else
        redirect_to conversation_path(@conversation), alert: "[QA] Сообщение не отправлено (#{result.error})."
      end
    end

    def fake_peer_end
      return ended_alert if @conversation.ended_at.present?

      result = Conversations::End.new(
        conversation_id: @conversation.id,
        actor_anon_id: @peer_anon_id,
        reason: "ended"
      ).call

      if result.ok?
        redirect_to conversation_path(@conversation), notice: "[QA] Peer завершил разговор."
      else
        redirect_to conversation_path(@conversation), alert: "[QA] Не удалось завершить (#{result.error})."
      end
    end

    private

    def load_conversation
      @conversation = Conversation.find_by(id: params[:id])
      return if @conversation

      redirect_back fallback_location: root_path, alert: "[QA] Conversation не найден."
    end

    def ensure_peer_exists!
      return unless @conversation

      self_id = current_user&.anon_id
      @peer_anon_id =
        if @conversation.peer_a_anon_id == self_id
          @conversation.peer_b_anon_id
        elsif @conversation.peer_b_anon_id == self_id
          @conversation.peer_a_anon_id
        end

      return if @peer_anon_id

      redirect_back fallback_location: root_path, alert: "[QA] Вы не участник этого разговора."
    end

    def pick_body(kind)
      case kind
      when "link" then LINK_MESSAGES.sample
      when "custom" then params[:text].to_s.presence || RANDOM_MESSAGES.sample
      else RANDOM_MESSAGES.sample
      end
    end

    def ended_alert
      redirect_to conversation_path(@conversation), alert: "[QA] Разговор уже завершён."
    end

    def truncate_inline(text)
      text.length > 40 ? "#{text[0, 40]}…" : text
    end
  end
end
