# frozen_string_literal: true

require "rails_helper"

RSpec.describe Moderation::AntiGrooming do
  let(:sender) { "anon-a" }

  describe ".check" do
    it "allows benign small talk" do
      messages = [ { sender: sender, body: "привет" } ]
      expect(described_class.check(messages, sender_anon_id: sender)).to be_allow
    end

    it "flags minor age mentions in early messages" do
      messages = [ { sender: sender, body: "мне 15 лет" } ]
      result = described_class.check(messages, sender_anon_id: sender)
      expect(result).to be_flag
      expect(result.reasons).to include(:minor_age_mention)
    end

    it "flags early photo requests" do
      messages = [ { sender: sender, body: "скинь фото пожалуйста" } ]
      result = described_class.check(messages, sender_anon_id: sender)
      expect(result).to be_flag
      expect(result.reasons).to include(:photo_request_early)
    end
  end
end
