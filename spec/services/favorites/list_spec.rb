# frozen_string_literal: true

require "rails_helper"

RSpec.describe Favorites::List do
  let(:me) { create(:user, :onboarded, interest_tags: %w[music books]) }
  let(:peer_a) { create(:user, :onboarded, mood: "quiet", bio: "Сова.", interest_tags: %w[music tech]) }
  let(:peer_b) { create(:user, :onboarded, mood: "talk") }

  it "returns alive favorites ordered by last_message_at desc" do
    older = create(:favorite, user_anon_id: me.anon_id, peer_anon_id: peer_b.anon_id,
                              last_message_at: 1.day.ago)
    newer = create(:favorite, user_anon_id: me.anon_id, peer_anon_id: peer_a.anon_id,
                              last_message_at: 1.minute.ago)
    create(:favorite, :removed, user_anon_id: me.anon_id, peer_anon_id: create(:user).anon_id)

    result = described_class.new(actor_anon_id: me.anon_id).call

    expect(result.map { |e| e.favorite.id }).to eq([ newer.id, older.id ])
  end

  it "marks an entry as mutual when the peer favorites the actor back" do
    create(:favorite, user_anon_id: me.anon_id,     peer_anon_id: peer_a.anon_id)
    create(:favorite, user_anon_id: peer_a.anon_id, peer_anon_id: me.anon_id)

    result = described_class.new(actor_anon_id: me.anon_id).call

    expect(result.first.mutual?).to be true
  end

  it "computes common interests against the actor" do
    create(:favorite, user_anon_id: me.anon_id, peer_anon_id: peer_a.anon_id)

    result = described_class.new(actor_anon_id: me.anon_id).call

    expect(result.first.common_interests).to eq(%w[music])
  end
end
