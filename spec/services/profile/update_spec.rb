# frozen_string_literal: true

require "rails_helper"

RSpec.describe Profile::Update do
  let(:user) do
    create(:user, :onboarded, mood: "talk", interest_tags: %w[books music], bio: "old bio")
  end

  it "saves new mood, tags and bio together" do
    outcome = described_class.new(
      user: user,
      attrs: { mood: "quiet", interest_tags: %w[games travel], bio: "new bio" }
    ).call

    expect(outcome).to be_success
    user.reload
    expect(user.mood).to eq("quiet")
    expect(user.interest_tags).to eq(%w[games travel])
    expect(user.bio).to eq("new bio")
  end

  it "leaves untouched attrs alone" do
    outcome = described_class.new(user: user, attrs: { mood: "argue" }).call

    expect(outcome).to be_success
    user.reload
    expect(user.mood).to eq("argue")
    expect(user.interest_tags).to eq(%w[books music])
    expect(user.bio).to eq("old bio")
  end

  it "clears bio when a blank string is submitted" do
    outcome = described_class.new(user: user, attrs: { bio: "  " }).call

    expect(outcome).to be_success
    expect(user.reload.bio).to be_nil
  end

  it "rejects unknown mood values via the model validation" do
    outcome = described_class.new(user: user, attrs: { mood: "ecstatic" }).call

    expect(outcome).not_to be_success
    expect(outcome.errors).to be_present
    expect(user.reload.mood).to eq("talk")
  end

  it "trims and dedupes interest tags" do
    outcome = described_class.new(
      user: user,
      attrs: { interest_tags: [ " books ", "books", "", "tech", nil ] }
    ).call

    expect(outcome).to be_success
    expect(user.reload.interest_tags).to eq(%w[books tech])
  end

  it "trims bio to BIO_MAX" do
    long = "a" * (User::BIO_MAX + 50)

    described_class.new(user: user, attrs: { bio: long }).call

    expect(user.reload.bio.length).to eq(User::BIO_MAX)
  end
end
