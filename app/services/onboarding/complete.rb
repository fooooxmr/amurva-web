# frozen_string_literal: true

module Onboarding
  class Complete
    Result = Struct.new(:user, :errors, keyword_init: true) do
      def success?
        errors.blank?
      end
    end

    class << self
      # Find or create anonymous user; idempotent for same anon_id.
      #
      # `locale_hint` (если передан) — обычно `I18n.locale.to_s`,
      # вычисленный в `ApplicationController` из cookie/Accept-Language.
      # Используется для дефолта `preferred_languages` нового юзера,
      # чтобы он сразу попал в подходящую языковую очередь.
      def ensure_user!(anon_id, locale_hint: nil)
        user = User.find_or_initialize_by(anon_id: anon_id)
        if user.new_record?
          user.nickname_seed = SecureRandom.random_number(1_000_000)
          user.nickname = unique_nickname
          hint = locale_hint.to_s.presence_in(User::LANGUAGES) || "ru"
          user.locale = hint
          user.preferred_languages = [ hint ]
          user.save!
        end
        user
      end

      def confirm_age!(user:, confirmed:)
        return failure(user, [ I18n.t("onboarding.errors.age_required") ]) unless confirmed

        user.age_confirmed = true
        user.age_confirmed_at = Time.current
        persist(user)
      end

      def set_mood!(user:, mood:, preferred_languages: nil)
        user.mood = mood
        if preferred_languages
          cleaned = Array(preferred_languages).map(&:to_s).map(&:strip).reject(&:blank?)
          cleaned = cleaned.select { |l| User::LANGUAGES.include?(l) }.uniq
          # При полностью пустом выборе берём текущую locale (она же
          # I18n.locale → Accept-Language/IP) — никогда не оставляем
          # пользователя без язык-очереди.
          if cleaned.empty?
            fallback = user.locale.to_s
            cleaned = User::LANGUAGES.include?(fallback) ? [ fallback ] : User::DEFAULT_LANGUAGES
          end
          user.preferred_languages = cleaned
        end
        persist(user)
      end

      def finalize!(user:, interest_tags: [], bio: nil)
        user.interest_tags = Array(interest_tags).map(&:to_s).map(&:strip).reject(&:blank?)
        if bio
          trimmed = bio.to_s.strip
          user.bio = trimmed.empty? ? nil : trimmed[0, User::BIO_MAX]
        end
        persist(user)
      end

      private

      def persist(user)
        if user.save
          Result.new(user: user, errors: [])
        else
          failure(user, user.errors.full_messages)
        end
      end

      def failure(user, messages)
        Result.new(user: user, errors: Array(messages))
      end

      ADJECTIVES = %w[Night Swift Calm Quiet Soft Bright Cool Warm Bold Gentle].freeze
      NOUNS = %w[Owl Fox Sea Moon Wave Star Mint Tea Lark Finch Pine Maple Brook].freeze

      def unique_nickname
        8.times do
          base = "#{ADJECTIVES.sample}#{NOUNS.sample}-#{rand(100..999)}"
          return base unless User.exists?(nickname: base)
        end
        "#{ADJECTIVES.sample}#{NOUNS.sample}-#{SecureRandom.hex(3)}"
      end
    end
  end
end
