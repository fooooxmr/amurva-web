# frozen_string_literal: true

class ConversationChannel < ApplicationCable::Channel
  def subscribed
    conversation = Conversation.find_by(id: params[:conversation_id])
    return reject unless conversation && participant?(conversation)

    @conversation_id = conversation.id
    stream_for conversation

    replay_ended_if_already_closed(conversation)
  end

  # Клиент шлёт `perform("typing")` debounced раз в 2с пока юзер
  # действительно печатает. Мы транслируем событие в общий поток
  # conversation, чтобы peer-табы получили его через тот же
  # subscription, через который приходят сообщения. Без записи
  # в БД и без модерации — чисто ephemeral.
  def typing
    return if @conversation_id.blank?

    ConversationChannel.broadcast_to(
      Conversation.find_by(id: @conversation_id),
      { event: "typing", from: current_user.anon_id }
    )
  end

  def speak(data)
    return if @conversation_id.blank?

    body = normalized_message_body(data)
    reply_to_mid = normalized_reply_to(data)

    outcome = Messages::Send.new(
      conversation_id: @conversation_id,
      sender_anon_id: current_user.anon_id,
      body: body,
      reply_to_mid: reply_to_mid
    ).call

    return if outcome.ok?

    transmit(
      {
        event: "error",
        conversation_id: @conversation_id,
        code: outcome.error.to_s
      }
    )
  end

  private

  def normalized_message_body(data)
    hash =
      case data
      when nil then {}
      when ActionController::Parameters then data.to_unsafe_h
      when Hash then data
      else {}
      end
    indifferent = hash.with_indifferent_access
    indifferent[:message].to_s
  end

  def normalized_reply_to(data)
    hash =
      case data
      when nil then {}
      when ActionController::Parameters then data.to_unsafe_h
      when Hash then data
      else {}
      end
    indifferent = hash.with_indifferent_access
    mid = indifferent[:reply_to_mid].to_s
    mid.empty? ? nil : mid
  end

  def participant?(conversation)
    [ conversation.peer_a_anon_id, conversation.peer_b_anon_id ].include?(current_user.anon_id)
  end

  # Resolves the `ended` race: if `Conversations::End` ran and broadcast
  # `{event: "ended", ...}` BEFORE this peer's `ConversationChannel`
  # subscription was established (e.g. the other peer ended/reported/blocked
  # while this tab was navigating or its WS was throttled), the second peer
  # would otherwise keep the active toolbar + input until a manual reload.
  # We replay the broadcast once on subscribe so the existing JS handler
  # in chat_controller.js can switch the UI to read-only mode. See issue #8.
  def replay_ended_if_already_closed(conversation)
    return if conversation.ended_at.blank?
    # Persistent-чат после promote живёт со взведённым `ended_at`, но
    # для клиента он остаётся открытым — повторять `ended` событие
    # нельзя, иначе chat-controller заблокирует ввод и тулбар.
    return if conversation.persistent?

    transmit(
      {
        event: "ended",
        conversation_id: conversation.id,
        reason: conversation.end_reason
      }
    )
  end
end
