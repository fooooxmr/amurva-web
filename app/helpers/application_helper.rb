module ApplicationHelper
  def browser_title
    base = t("app.name")
    return base if @page_title.blank?

    "#{@page_title} · #{base}"
  end
end
