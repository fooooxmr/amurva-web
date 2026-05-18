# frozen_string_literal: true

class PagesController < ApplicationController
  before_action :assign_page_title

  def privacy
  end

  def terms
  end

  def community_guidelines
  end

  def about
  end

  private

  def assign_page_title
    @page_title = t(".title")
  end
end
