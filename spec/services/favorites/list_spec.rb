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

  describe "pagination" do
    it "limits to per_page and exposes total_count + total_pages" do
      6.times do |i|
        peer = create(:user, :onboarded, mood: "quiet")
        create(:favorite, user_anon_id: me.anon_id, peer_anon_id: peer.anon_id,
                          last_message_at: i.days.ago)
      end

      page1 = described_class.new(actor_anon_id: me.anon_id, page: 1, per: 4).call
      page2 = described_class.new(actor_anon_id: me.anon_id, page: 2, per: 4).call

      expect(page1.entries.size).to eq(4)
      expect(page2.entries.size).to eq(2)
      expect(page1.total_count).to eq(6)
      expect(page1.total_pages).to eq(2)
      expect(page1.first_page?).to be true
      expect(page2.last_page?).to be true
    end
  end

  describe "last_message preview" do
    let(:mutual_peer) { create(:user, :onboarded, mood: "talk") }
    let(:conv) do
      a, b = [ me.anon_id, mutual_peer.anon_id ].minmax
      create(:conversation, peer_a_anon_id: a, peer_b_anon_id: b,
                            persistent: true, ended_at: 1.day.ago, end_reason: "promoted")
    end

    before do
      create(:favorite, user_anon_id: me.anon_id, peer_anon_id: mutual_peer.anon_id)
      # Создаём два сообщения; берётся самое свежее.
      PersistentMessage.create!(
        conversation_id: conv.id,
        sender_anon_id: mutual_peer.anon_id,
        body: "Привет!", kind: "text", created_at: 2.hours.ago
      )
      PersistentMessage.create!(
        conversation_id: conv.id,
        sender_anon_id: me.anon_id,
        body: "Привет ещё раз :)", kind: "text", created_at: 1.minute.ago
      )
    end

    it "exposes last_message body + sender + timestamp" do
      result = described_class.new(actor_anon_id: me.anon_id).call
      entry = result.first

      expect(entry.last_message[:body]).to eq("Привет ещё раз :)")
      expect(entry.last_message[:sender_anon_id]).to eq(me.anon_id)
      expect(entry.last_message_preview).to eq("Привет ещё раз :)")
    end

    it "truncates long preview" do
      PersistentMessage.create!(
        conversation_id: conv.id,
        sender_anon_id: mutual_peer.anon_id,
        body: "x" * 250, kind: "text", created_at: 1.second.ago
      )
      entry = described_class.new(actor_anon_id: me.anon_id).call.first
      expect(entry.last_message_preview.length).to eq(100)
      expect(entry.last_message_preview).to end_with("…")
    end

    it "ignores messages hidden_for the actor" do
      PersistentMessage.last.update!(hidden_for: [ me.anon_id ])
      entry = described_class.new(actor_anon_id: me.anon_id).call.first
      expect(entry.last_message_preview).to eq("Привет!")
    end
  end
end
