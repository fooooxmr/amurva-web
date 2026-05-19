# frozen_string_literal: true

require "rails_helper"
require "moderation/underage_detector"

RSpec.describe Moderation::UnderageDetector do
  describe ".scan" do
    context "russian self-declarations" do
      [
        "Мне 16",
        "мне 15 лет",
        "мне всего 14",
        "Я школьник",
        "Я школьница, скучно",
        "я несовершеннолетний",
        "я несовершеннолетняя",
        "Я в 8 классе",
        "у меня 17 лет"
      ].each do |phrase|
        it "детектит «#{phrase}»" do
          result = described_class.scan(phrase)
          expect(result).to be_detected, "expected #{phrase.inspect} to be detected"
          expect(result.reasons).not_to be_empty
        end
      end
    end

    context "english self-declarations" do
      [
        "i'm 16",
        "I am 14 years old",
        "im 15",
        "I'm a minor",
        "I am underage",
        "i'm under 18"
      ].each do |phrase|
        it "детектит «#{phrase}»" do
          expect(described_class.scan(phrase)).to be_detected
        end
      end
    end

    context "ложные срабатывания НЕ должны ловиться" do
      [
        "Мне 25 лет, давно живу один",
        "сегодня уже 18 минут пишу",
        "я в Москве учусь",
        "ему 14, моему племяннику",
        "I am 28 years old",
        "she is 16",
        "code 17 fixed it"
      ].each do |phrase|
        it "пропускает «#{phrase}»" do
          expect(described_class.scan(phrase)).not_to be_detected
        end
      end
    end
  end
end
