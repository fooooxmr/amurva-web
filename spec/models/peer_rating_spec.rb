# frozen_string_literal: true

require "rails_helper"

RSpec.describe PeerRating, type: :model do
  let(:rater) { create(:user, :onboarded) }
  let(:target) { create(:user, :onboarded) }
  let(:conversation) { create(:conversation, peer_a_anon_id: rater.anon_id, peer_b_anon_id: target.anon_id) }

  def build_rating(**overrides)
    described_class.new(
      rater_anon_id: rater.anon_id,
      target_anon_id: target.anon_id,
      conversation_id: conversation.id,
      sentiment: "positive",
      tags: [],
      **overrides
    )
  end

  it "валидно с минимальными полями" do
    expect(build_rating).to be_valid
  end

  it "auto-присваивает ULID id" do
    rating = build_rating
    rating.valid?
    expect(rating.id).to match(/\A[0-9A-Z]{26}\z/)
  end

  it "отклоняет неизвестные теги" do
    rating = build_rating(tags: %w[warm noisy_unknown_tag])
    expect(rating).not_to be_valid
    expect(rating.errors[:tags].first).to include("unknown")
  end

  it "запрещает self-rating" do
    rating = build_rating(target_anon_id: rater.anon_id)
    expect(rating).not_to be_valid
  end

  it "уникален по (rater, target, conversation)" do
    build_rating.save!
    dup = build_rating
    expect { dup.save! }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  describe ".aggregate_tags_for" do
    it "tally'ит теги по target'у" do
      build_rating(tags: %w[warm deep]).save!

      another_rater = create(:user, :onboarded)
      another_conv = create(:conversation,
                            peer_a_anon_id: another_rater.anon_id,
                            peer_b_anon_id: target.anon_id)
      described_class.create!(
        id: ULID.generate,
        rater_anon_id: another_rater.anon_id,
        target_anon_id: target.anon_id,
        conversation_id: another_conv.id,
        sentiment: "positive",
        tags: %w[warm funny]
      )

      agg = described_class.aggregate_tags_for(target.anon_id)
      expect(agg["warm"]).to eq(2)
      expect(agg["deep"]).to eq(1)
      expect(agg["funny"]).to eq(1)
    end
  end
end
