# frozen_string_literal: true

class ConversationChannel < ApplicationCable::Channel
  def subscribed
    conversation = Conversation.find_by(id: params[:conversation_id])
    reject unless conversation && participant?(conversation)

    @conversation_id = conversation.id
    stream_for conversation
  end

  def speak(data)
    return if @conversation_id.blank?

    body = normalized_message_body(data)

    Messages::Send.new(
      conversation_id: @conversation_id,
      sender_anon_id: current_user.anon_id,
      body: body
    ).call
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

  def participant?(conversation)
    [ conversation.peer_a_anon_id, conversation.peer_b_anon_id ].include?(current_user.anon_id)
  end
end
