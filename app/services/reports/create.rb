# frozen_string_literal: true

module Reports
  class Create
    SNAPSHOT_LIMIT = 5

    Result = Struct.new(:ok?, :error, :report, keyword_init: true)

    def self.success(report)
      Result.new(ok?: true, error: nil, report: report)
    end

    def self.failure(error)
      Result.new(ok?: false, error: error, report: nil)
    end

    def initialize(conversation_id:, reporter_anon_id:, target_anon_id:, reason:, redis: nil)
      @conversation_id = conversation_id.to_s
      @reporter_anon_id = reporter_anon_id.to_s
      @target_anon_id = target_anon_id.to_s
      @reason = reason.to_s
      @redis = redis
    end

    def call
      conversation = Conversation.find_by(id: @conversation_id)
      return self.class.failure(:not_found) unless conversation
      return self.class.failure(:forbidden) unless participant?(conversation)
      return self.class.failure(:invalid_reason) unless Report::REASONS.include?(@reason)

      report = nil
      ActiveRecord::Base.transaction do
        report = Report.create!(
          conversation: conversation,
          reporter_anon_id: @reporter_anon_id,
          target_anon_id: @target_anon_id,
          reason: @reason,
          status: "pending"
        )
        snapshot_messages!(conversation, report.reason)
        conversation.update!(flagged: true)
        User.where(anon_id: @target_anon_id).update_all("abuse_score = abuse_score + 10")
      end

      Conversations::End.new(
        conversation_id: conversation.id,
        actor_anon_id: @reporter_anon_id,
        reason: "reported"
      ).call

      self.class.success(report)
    end

    private

    def participant?(conversation)
      [ conversation.peer_a_anon_id, conversation.peer_b_anon_id ].include?(@reporter_anon_id)
    end

    def snapshot_messages!(conversation, reason)
      Messages::Store.new(conversation.id, redis: @redis).recent(limit: SNAPSHOT_LIMIT).each do |msg|
        FlaggedMessage.create!(
          conversation: conversation,
          sender_anon_id: msg[:sender],
          body_ciphertext: Anonymity::MessageCipher.encrypt(msg[:body].to_s),
          reason: reason
        )
      end
    end
  end
end
