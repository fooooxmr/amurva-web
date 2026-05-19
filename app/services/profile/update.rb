# frozen_string_literal: true

module Profile
  # Применяет апдейт профиля онбордившегося пользователя (E10).
  # Принимаем те же поля, что и онбординг — mood / interest_tags / bio —
  # но без age-checkbox: возраст подтверждается только один раз.
  class Update
    Result = Struct.new(:user, :errors, keyword_init: true) do
      def success?
        errors.blank?
      end
    end

    def initialize(user:, attrs:)
      @user = user
      @attrs = attrs.to_h.with_indifferent_access
    end

    def call
      apply_mood
      apply_interest_tags
      apply_bio

      if @user.save
        Result.new(user: @user, errors: [])
      else
        Result.new(user: @user, errors: @user.errors.full_messages)
      end
    end

    private

    def apply_mood
      return unless @attrs.key?(:mood)

      mood = @attrs[:mood].to_s.strip
      @user.mood = mood unless mood.empty?
    end

    def apply_interest_tags
      return unless @attrs.key?(:interest_tags)

      tags = Array(@attrs[:interest_tags]).map(&:to_s).map(&:strip).reject(&:blank?).uniq
      @user.interest_tags = tags
    end

    def apply_bio
      return unless @attrs.key?(:bio)

      trimmed = @attrs[:bio].to_s.strip
      @user.bio = trimmed.empty? ? nil : trimmed[0, User::BIO_MAX]
    end
  end
end
