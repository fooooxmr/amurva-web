# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Matching + chat critical path", type: :request do
  include ActiveJob::TestHelper

  let(:mood) { "talk" }
  let(:alice) { create(:user, :onboarded, mood: mood) }
  let(:bob) { create(:user, :onboarded, mood: mood) }
  let(:redis) { Rails.application.config.redis }

  def enqueue_and_pair!(user)
    sign_in_anon!(user)
    post matching_path
    perform_enqueued_jobs(only: Matching::TryPairJob)
  end

  it "pairs two onboarded users with the same mood and allows chat messages" do
    enqueue_and_pair!(alice)
    expect(response).to redirect_to(matching_path)
    expect(Conversation.count).to eq(0)

    enqueue_and_pair!(bob)
    expect(Conversation.count).to eq(1)

    conversation = Conversation.last
    peers = [ conversation.peer_a_anon_id, conversation.peer_b_anon_id ]
    expect(peers).to contain_exactly(alice.anon_id, bob.anon_id)

    sign_in_anon!(alice)
    get conversation_path(conversation)
    expect(response).to have_http_status(:ok)

    outcome = Messages::Send.new(
      conversation_id: conversation.id,
      sender_anon_id: alice.anon_id,
      body: "Привет от Alice",
      redis: redis
    ).call
    expect(outcome).to be_ok

    sign_in_anon!(bob)
    get conversation_path(conversation)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Привет от Alice")

    bob_send = Messages::Send.new(
      conversation_id: conversation.id,
      sender_anon_id: bob.anon_id,
      body: "Ответ Bob",
      redis: redis
    ).call
    expect(bob_send).to be_ok
  end

  it "allows PII payloads on the server (client shows confirm)" do
    conversation = create(
      :conversation,
      peer_a_anon_id: [ alice.anon_id, bob.anon_id ].min,
      peer_b_anon_id: [ alice.anon_id, bob.anon_id ].max,
      mood: mood
    )

    outcome = Messages::Send.new(
      conversation_id: conversation.id,
      sender_anon_id: alice.anon_id,
      body: "звони +79991234567",
      redis: redis
    ).call

    expect(outcome).to be_ok
    expect(Messages::Store.new(conversation.id, redis: redis).recent).not_to be_empty
  end

  it "blocks matching before age gate" do
    minor = create(:user, age_confirmed: false, mood: nil)
    sign_in_anon!(minor)

    post matching_path

    expect(response).to redirect_to(age_onboarding_path)
    expect(redis.zcard("match:#{mood}:ru")).to eq(0)
  end
end
