# frozen_string_literal: true

module Qa
  # Test-only matchmaking helper that pairs the current user with a freshly
  # synthesized fake peer. Skips the regular Redis queue path; deterministic
  # so manual regression of E3 actions (end/report/block) and the chat itself
  # works from a single browser tab.
  class MatchingController < BaseController
    def fake_peer
      return redirect_with_alert(:not_onboarded) unless current_user&.age_confirmed? && current_user.mood.present?
      return redirect_with_alert(:banned) if current_user.banned?

      peer = build_fake_peer(mood: current_user.mood)
      conversation = pair!(current_user, peer)

      redirect_to conversation_path(conversation), notice: "[QA] Фейковый собеседник создан и сматчен."
    end

    def clear_cooldown
      redis = Rails.application.config.redis
      keys = redis.scan_each(match: "match:cooldown:*").to_a
      redis.del(*keys) if keys.any?
      redirect_back fallback_location: matching_path, notice: "[QA] Очищено cooldown-ключей: #{keys.size}."
    end

    def clear_queue
      redis = Rails.application.config.redis
      keys = redis.scan_each(match: "match:*").reject { |k| k.start_with?("match:cooldown:") }
      redis.del(*keys) if keys.any?
      redirect_back fallback_location: matching_path, notice: "[QA] Очищено очередей matching: #{keys.size}."
    end

    private

    def build_fake_peer(mood:)
      peer = User.new(
        anon_id: "QA#{ULID.generate}",
        nickname: "QA-Peer-#{SecureRandom.hex(3)}",
        nickname_seed: SecureRandom.random_number(1_000_000),
        locale: "ru",
        mood: mood,
        age_confirmed: true,
        age_confirmed_at: Time.current
      )
      peer.save!
      peer
    end

    def pair!(real_user, fake_peer)
      peer_a, peer_b = [ real_user.anon_id, fake_peer.anon_id ].minmax
      Conversation.create!(
        peer_a_anon_id: peer_a,
        peer_b_anon_id: peer_b,
        mood: real_user.mood,
        started_at: Time.current
      )
    end

    def redirect_with_alert(reason)
      message =
        case reason
        when :not_onboarded then "[QA] Сначала пройдите онбординг."
        when :banned then "[QA] Текущий пользователь забанен."
        else "[QA] Невозможно создать пару."
        end
      redirect_to root_path, alert: message
    end
  end
end
