# frozen_string_literal: true

require "rails_helper"

RSpec.describe Moderation::MessageScanner do
  describe ".scan" do
    it "allows normal text" do
      result = described_class.scan("привет, как дела?")
      expect(result).to be_allow
    end

    it "flags PII without blocking on server" do
      result = described_class.scan("звони +79991234567")
      expect(result).to be_pii
      expect(result.reasons).to include(:phone)
    end

    it "blocks threat triggers" do
      result = described_class.scan("pet_threat_block_trigger в чате")
      expect(result).to be_block
    end

    it "bans csam sentinel triggers" do
      result = described_class.scan("pet_csam_ban_trigger")
      expect(result).to be_ban
    end

    it "blocks scam patterns" do
      result = described_class.scan("pet_scam_block_trigger предложение")
      expect(result).to be_block
    end

    it "blocks scam regex patterns" do
      result = described_class.scan("гарантированный доход без риска")
      expect(result).to be_block
    end
  end
end
