# frozen_string_literal: true

module Matching
  # Minimal stub: enqueues a user id into Redis sorted set `match:{mood}:ru`.
  class Enqueue
    def initialize(mood:, user_id:, score: Time.current.to_f, redis: nil)
      @mood = mood.to_s
      @user_id = user_id.to_s
      @score = score
      @redis = redis
    end

    def call
      client.zadd(key, @score, @user_id)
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
