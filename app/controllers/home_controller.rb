# frozen_string_literal: true

class HomeController < ApplicationController
  def index
    @page_title = t("home.title")
  end
end
