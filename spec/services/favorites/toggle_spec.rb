# frozen_string_literal: true

require "rails_helper"

RSpec.describe Favorites::Toggle do
  let(:actor) { create(:user, :onboarded) }
  let(:peer)  { create(:user, :onboarded) }

  it "adds a favorite when none exists" do
    result = described_class.new(actor_anon_id: actor.anon_id,
                                 peer_anon_id: peer.anon_id).call

    expect(result.ok?).to be true
    expect(result.state).to eq(:added)
    expect(Favorite.alive.find_by(user_anon_id: actor.anon_id, peer_anon_id: peer.anon_id)).to be_present
  end

  it "soft-removes a favorite when it already exists (alive)" do
    create(:favorite, user_anon_id: actor.anon_id, peer_anon_id: peer.anon_id)

    result = described_class.new(actor_anon_id: actor.anon_id,
                                 peer_anon_id: peer.anon_id).call

    expect(result.state).to eq(:removed)
    expect(Favorite.alive.find_by(user_anon_id: actor.anon_id, peer_anon_id: peer.anon_id)).to be_nil
    expect(Favorite.find_by(user_anon_id: actor.anon_id, peer_anon_id: peer.anon_id).removed_at).to be_present
  end

  it "re-adds a favorite that was previously soft-removed" do
    create(:favorite, :removed, user_anon_id: actor.anon_id, peer_anon_id: peer.anon_id)

    result = described_class.new(actor_anon_id: actor.anon_id,
                                 peer_anon_id: peer.anon_id).call

    expect(result.state).to eq(:added)
    expect(Favorite.alive.where(user_anon_id: actor.anon_id, peer_anon_id: peer.anon_id).count).to eq(1)
  end

  it "rejects self-favoriting" do
    result = described_class.new(actor_anon_id: actor.anon_id,
                                 peer_anon_id: actor.anon_id).call

    expect(result.ok?).to be false
    expect(result.error[:code]).to eq(:invalid)
  end

  it "rejects blank ids" do
    result = described_class.new(actor_anon_id: "", peer_anon_id: peer.anon_id).call

    expect(result.ok?).to be false
  end
end
