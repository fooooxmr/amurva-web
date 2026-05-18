# frozen_string_literal: true

require "rails_helper"

RSpec.describe MatchingChannel, type: :channel do
  let(:user) { create(:user, :onboarded) }

  before { stub_connection current_user: user }

  describe "subscription" do
    it "confirms streaming from the anon-specific matching bucket" do
      subscribe

      expect(subscription).to be_confirmed
      expect(subscription).to have_stream_from("matching:#{user.anon_id}")
    end
  end
end
