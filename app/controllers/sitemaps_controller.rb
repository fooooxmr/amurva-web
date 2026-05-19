# frozen_string_literal: true

class SitemapsController < ApplicationController
  skip_before_action :ensure_anon_id_cookie

  HOST = ENV.fetch("CANONICAL_HOST", "maskchat.app")

  def index
    @entries = build_entries
    response.set_header("Content-Type", "application/xml")
    render :index
  end

  private

  def build_entries
    entries = [
      { loc: "https://#{HOST}/",                 priority: 1.0, changefreq: "daily" },
      { loc: "https://#{HOST}/legal",            priority: 0.6, changefreq: "monthly" },
      { loc: "https://#{HOST}/en/legal",         priority: 0.6, changefreq: "monthly" },
      { loc: "https://#{HOST}/report",           priority: 0.5, changefreq: "yearly" },
      { loc: "https://#{HOST}/dsr-request",      priority: 0.5, changefreq: "yearly" }
    ]
    LegalController::DOCUMENTS.each do |slug, spec|
      ru_path = Rails.root.join("app", "legal", spec[:single_lang] ? "#{slug}.md" : "#{slug}.ru.md")
      lastmod = File.exist?(ru_path) ? File.mtime(ru_path).strftime("%Y-%m-%d") : nil
      entries << { loc: "https://#{HOST}/legal/#{slug}",       priority: 0.7, changefreq: "monthly", lastmod: lastmod }
      unless spec[:single_lang]
        entries << { loc: "https://#{HOST}/en/legal/#{slug}",    priority: 0.7, changefreq: "monthly", lastmod: lastmod }
      end
    end
    entries
  end
end
