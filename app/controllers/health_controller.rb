# frozen_string_literal: true

class HealthController < ApplicationController
  skip_before_action :ensure_anon_id_cookie

  def show
    render json: { status: "ok" }
  end
end
