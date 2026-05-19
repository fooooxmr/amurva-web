# frozen_string_literal: true

require "rails_helper"

# Listener live-only когда юзер реально стоит в очереди И находится не
# на самой /matching странице (там работает основной chat-controller).
# Эти кейсы держат логику layout-conditional render'а stable.
RSpec.describe "Background matching listener", type: :request do
  let(:user)  { create(:user, :onboarded, mood: "talk") }
  let(:redis) { Rails.application.config.redis }

  before do
    sign_in_anon!(user)
    redis.del("match:talk:ru")
  end

  it "renders the listener on /favorites when the user is in the queue" do
    Matching::Enqueue.new(mood: "talk", user_id: user.anon_id).call

    get favorites_path

    expect(response.body).to include('data-controller="matching-listener"')
  end

  it "does NOT render the listener on /matching itself (avoids double-subscribe)" do
    Matching::Enqueue.new(mood: "talk", user_id: user.anon_id).call

    get matching_path

    expect(response.body).not_to include('data-controller="matching-listener"')
  end

  it "does NOT render the listener when the user is not in the queue" do
    # пустая очередь — никакого фонового слушателя
    get favorites_path

    expect(response.body).not_to include('data-controller="matching-listener"')
  end
end
