# frozen_string_literal: true

module Users
  # Records a one-way block so matching will not pair these peers again (pet-MVP).
  class BlockPeer
    TTL = 30.days

    Result = Struct.new(:ok?, :error, keyword_init: true)

    def self.success
      Result.new(ok?: true, error: nil)
    end

    def self.failure(error)
      Result.new(ok?: false, error: error)
    end

    def initialize(blocker_anon_id:, blocked_anon_id:, redis: nil)
      @blocker_anon_id = blocker_anon_id.to_s
      @blocked_anon_id = blocked_anon_id.to_s
      @redis = redis
    end

    def call
      return self.class.failure(:self_block) if @blocker_anon_id == @blocked_anon_id

      client.sadd(block_key(@blocker_anon_id), @blocked_anon_id)
      client.expire(block_key(@blocker_anon_id), TTL.to_i)

      self.class.success
    end

    def self.blocked?(blocker_anon_id, blocked_anon_id, redis: nil)
      client = redis || Rails.application.config.redis
      client.sismember(block_key(blocker_anon_id), blocked_anon_id.to_s)
    end

    def self.block_key(anon_id)
      "block:user:#{anon_id}"
    end

    private

    def client
      @redis || Rails.application.config.redis
    end

    def block_key(anon_id)
      self.class.block_key(anon_id)
    end
  end
end
