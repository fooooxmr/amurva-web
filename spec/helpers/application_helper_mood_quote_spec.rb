# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationHelper, type: :helper do
  describe "#mood_quote" do
    User::MOODS.each do |mood|
      it "returns a non-blank quote for mood=#{mood}" do
        expect(helper.mood_quote(mood)).to be_present
      end

      it "has at least 50 distinct quotes in ru locale for mood=#{mood}" do
        quotes = I18n.with_locale(:ru) { I18n.t("mood_quotes.#{mood}") }
        expect(quotes).to be_an(Array)
        expect(quotes.size).to be >= 50
        expect(quotes.uniq.size).to eq(quotes.size)
      end

      it "has at least 50 distinct quotes in en locale for mood=#{mood}" do
        quotes = I18n.with_locale(:en) { I18n.t("mood_quotes.#{mood}") }
        expect(quotes).to be_an(Array)
        expect(quotes.size).to be >= 50
        expect(quotes.uniq.size).to eq(quotes.size)
      end
    end

    it "returns nil for blank input" do
      expect(helper.mood_quote(nil)).to be_nil
      expect(helper.mood_quote("")).to be_nil
    end

    it "returns nil for unknown moods" do
      expect(helper.mood_quote("__nope__")).to be_nil
    end
  end
end
