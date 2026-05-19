# frozen_string_literal: true

class BlockedController < ApplicationController
  skip_before_action :ensure_anon_id_cookie

  def uk
    response.set_header("X-Robots-Tag", "noindex")
    render :uk, status: :unavailable_for_legal_reasons
  end
end
