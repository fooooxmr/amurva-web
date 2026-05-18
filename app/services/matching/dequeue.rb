# frozen_string_literal: true

module Matching
  # Removes a user from the Redis match queue for the given mood.
  class Dequeue
    def initialize(mood:, user_id:, redis: nil)
      @mood = mood.to_s
      @user_id = user_id.to_s
      @redis = redis
    end

    def call
      client.zrem(key, @user_id)
    end

    private

    def client
      @redis || Rails.application.config.redis
    end

    def key
      "match:#{@mood}:ru"
    end
  end
end
