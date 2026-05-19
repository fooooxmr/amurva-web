# frozen_string_literal: true

# Markdown -> HTML for legal documents. Uses Redcarpet with safe defaults:
# no raw HTML, no autolink on bare URLs (we hand-link in markdown), tables
# and fenced code allowed because legal/*.md uses them extensively.
class LegalRenderer
  RENDERER = Redcarpet::Render::HTML.new(
    filter_html: true,
    no_styles:   true,
    safe_links_only: true,
    with_toc_data: true,
    link_attributes: { rel: "noopener noreferrer" }
  )

  EXTENSIONS = {
    autolink: false,
    tables: true,
    fenced_code_blocks: true,
    strikethrough: true,
    superscript: false,
    no_intra_emphasis: true,
    space_after_headers: true
  }.freeze

  PARSER = Redcarpet::Markdown.new(RENDERER, EXTENSIONS)

  def self.call(markdown)
    html = PARSER.render(markdown.to_s)
    html.html_safe
  end
end
