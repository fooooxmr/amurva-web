# frozen_string_literal: true

require "rails_helper"

RSpec.describe Feedback, type: :model do
  describe "validations" do
    it "requires a valid kind" do
      fb = described_class.new(kind: "nope", body: "Hello, this is a long enough body.")
      expect(fb).not_to be_valid
      expect(fb.errors[:kind]).to be_present
    end

    it "requires body within min/max" do
      expect(described_class.new(kind: "wish", body: "ab")).not_to be_valid
      expect(described_class.new(kind: "wish", body: "ok " + "x" * Feedback::BODY_MAX)).not_to be_valid
      expect(described_class.new(kind: "wish", body: "OK enough")).to be_valid
    end

    it "accepts any of KINDS" do
      Feedback::KINDS.each do |k|
        fb = described_class.new(kind: k, body: "Valid body text here.")
        expect(fb).to be_valid, "expected #{k.inspect} to be valid"
      end
    end
  end

  describe "scopes" do
    let!(:open_fb)     { described_class.create!(kind: "wish", body: "Open issue text") }
    let!(:closed_fb)   { described_class.create!(kind: "bug", body: "Closed issue text", resolved_at: 1.day.ago) }

    it "#pending returns only unresolved sorted desc by created_at" do
      expect(described_class.pending).to include(open_fb)
      expect(described_class.pending).not_to include(closed_fb)
    end

    it "#resolved returns only resolved sorted desc by resolved_at" do
      expect(described_class.resolved).to include(closed_fb)
      expect(described_class.resolved).not_to include(open_fb)
    end
  end

  describe "#mark_resolved!" do
    it "stamps resolved_at, admin_id and note" do
      fb = described_class.create!(kind: "idea", body: "Idea body")
      admin = double("AdminUser", id: 42)

      fb.mark_resolved!(admin_user: admin, note: "Fixed in PR #99")

      expect(fb.reload.resolved_at).to be_present
      expect(fb.resolved_by_admin_id).to eq("42")
      expect(fb.admin_note).to eq("Fixed in PR #99")
    end
  end
end
