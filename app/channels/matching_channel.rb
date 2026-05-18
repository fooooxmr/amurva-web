# frozen_string_literal: true

class MatchingChannel < ApplicationCable::Channel
  def subscribed
    stream_from "matching:#{current_user.anon_id}"
  end
end
