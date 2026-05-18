# frozen_string_literal: true

module Matching
  class TryPairJob < ApplicationJob
    queue_as :default

    def perform(mood)
      TryPair.new(mood: mood).call
    end
  end
end
