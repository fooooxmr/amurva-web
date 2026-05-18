# frozen_string_literal: true

if Rails.env.test?
  require "mock_redis"

  Rails.application.config.redis = MockRedis.new
else
  redis_url = ENV.fetch("REDIS_URL", "redis://localhost:6379/0")

  Rails.application.config.redis = Redis.new(url: redis_url)
end
