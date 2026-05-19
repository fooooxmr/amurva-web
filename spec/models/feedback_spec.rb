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
      expect(fb.status).to eq("resolved")
    end

    it "accepts status: 'dismissed' as alternative closure" do
      fb = described_class.create!(kind: "idea", body: "Idea body")
      fb.mark_resolved!(admin_user: double(id: 1), status: "dismissed")
      expect(fb.reload.status).to eq("dismissed")
      expect(fb.resolved_at).to be_present
    end
  end

  describe "public_token" do
    it "is generated automatically on create" do
      fb = described_class.create!(kind: "wish", body: "Hello team")
      expect(fb.public_token).to match(/\A[a-z0-9]{24}\z/)
    end

    it "uses default status 'open' on create" do
      fb = described_class.create!(kind: "wish", body: "Hello team")
      expect(fb.status).to eq("open")
    end

    it "is unique across feedbacks" do
      a = described_class.create!(kind: "wish", body: "First one")
      b = described_class.create!(kind: "bug",  body: "Second one")
      expect(a.public_token).not_to eq(b.public_token)
    end
  end

  describe "#reply_from_admin!" do
    let(:fb)    { described_class.create!(kind: "quote_suggestion", body: "talk: ...") }
    let(:admin) { double(id: 7) }

    it "stores reply body, replied_at, replied_by_id" do
      fb.reply_from_admin!(admin_user: admin, body: "  Спасибо, добавим!  ")
      fb.reload
      expect(fb.admin_reply).to eq("Спасибо, добавим!")
      expect(fb.admin_replied_at).to be_present
      expect(fb.admin_replied_by_id).to eq("7")
    end

    it "optionally changes status when valid" do
      fb.reply_from_admin!(admin_user: admin, body: "OK", new_status: "in_progress")
      expect(fb.reload.status).to eq("in_progress")
    end

    it "ignores invalid status value" do
      fb.reply_from_admin!(admin_user: admin, body: "OK", new_status: "garbage")
      expect(fb.reload.status).to eq("open")
    end
  end
end
