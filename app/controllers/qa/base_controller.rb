# frozen_string_literal: true

module Qa
  # Common safeguards for the QA test kit. Returns 404 in production-like envs
  # and exposes a uniform error helper to subclasses.
  class BaseController < ApplicationController
    before_action :ensure_qa_tools_enabled!

    private

    def ensure_qa_tools_enabled!
      return head :not_found if Rails.env.production?
      return if Rails.application.config.x.qa_tools_enabled

      head :not_found
    end
  end
end
