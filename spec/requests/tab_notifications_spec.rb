# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Tab notifications hook in layout", type: :request do
  context "with an onboarded user" do
    let(:me) { create(:user, :onboarded, mood: "talk") }

    before { sign_in_anon!(me) }

    it "renders the tab-notifications controller on /favorites with no active chat id" do
      get favorites_path

      expect(response.body).to include('data-controller="tab-notifications"')
      expect(response.body).to include('data-tab-notifications-active-chat-id-value=""')
      expect(response.body).to include('data-tab-notifications-on-matching-value="false"')
    end

    it "passes the conversation id when the user is in /conversations/:id" do
      peer = create(:user, :onboarded, mood: "talk")
      a, b = [ me.anon_id, peer.anon_id ].minmax
      conv = create(:conversation, peer_a_anon_id: a, peer_b_anon_id: b)

      get conversation_path(conv)

      expect(response.body).to include(
        %(data-tab-notifications-active-chat-id-value="#{conv.id}")
      )
    end

    it "marks the controller as on-matching=true when path starts with /matching" do
      get matching_path

      expect(response.body).to include('data-tab-notifications-on-matching-value="true"')
    end
  end

  context "without a signed-in user" do
    it "does not render the controller" do
      get root_path

      expect(response.body).not_to include('data-controller="tab-notifications"')
    end
  end
end
