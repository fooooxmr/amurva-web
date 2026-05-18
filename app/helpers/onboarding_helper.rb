# frozen_string_literal: true

module OnboardingHelper
  MOOD_META = {
    "talk" => { emoji: "💬", hint_key: "onboarding.mood.hints.talk" },
    "argue" => { emoji: "🔥", hint_key: "onboarding.mood.hints.argue" },
    "quiet" => { emoji: "🌙", hint_key: "onboarding.mood.hints.quiet" },
    "sad" => { emoji: "🌧️", hint_key: "onboarding.mood.hints.sad" },
    "flirt" => { emoji: "✨", hint_key: "onboarding.mood.hints.flirt" }
  }.freeze

  def mood_emoji(mood)
    MOOD_META.dig(mood.to_s, :emoji) || "💭"
  end

  def mood_hint(mood)
    key = MOOD_META.dig(mood.to_s, :hint_key)
    key ? t(key) : ""
  end

  def onboarding_stepper(current_step)
    render partial: "shared/onboarding_stepper", locals: { current_step: current_step, total_steps: 3 }
  end
end
