# frozen_string_literal: true

class MatchingChannel < ApplicationCable::Channel
  def subscribed
    stream_from "matching:#{current_user.anon_id}"

    replay_paired_if_already_matched
  end

  private

  # Resolves the «paired» race: if `Matching::TryPair` broadcast `paired`
  # to `matching:<anon_id>` BEFORE this connection subscribed, the Redis
  # Pub/Sub message is already gone. Replay it once on subscribe so the
  # second peer also auto-navigates to `/conversations/:id`. See issue #9.
  def replay_paired_if_already_matched
    conversation = Conversation
                     .active_for(current_user.anon_id)
                     .order(created_at: :desc)
                     .first
    return unless conversation

    transmit({ event: "paired", conversation_id: conversation.id })
  end
end
