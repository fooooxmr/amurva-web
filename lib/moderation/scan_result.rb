# frozen_string_literal: true

module Moderation
  class ScanResult
    attr_reader :decision, :reasons

    def initialize(decision:, reasons: [])
      @decision = decision
      @reasons = Array(reasons).freeze
    end

    %i[allow warn block ban pii flag].each do |sym|
      define_method(:"#{sym}?") { @decision == sym }
    end
  end
end
