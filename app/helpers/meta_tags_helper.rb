# Title, description and Open Graph tags for the layout's <head> (Le Wagon's launch checklist).
# Pages set their own title with content_for :meta_title, e.g. "Holiday hangout" → "Holiday hangout | SideQuest".
module MetaTagsHelper
  def meta_title
    return DEFAULT_META["meta_title"] unless content_for?(:meta_title)

    # safe_join: content_for's text is already escaped, so it mustn't be escaped twice ("You're").
    safe_join([content_for(:meta_title), " | ", DEFAULT_META["meta_product_name"]])
  end

  def meta_description
    content_for?(:meta_description) ? content_for(:meta_description) : DEFAULT_META["meta_description"]
  end

  # Absolute URL: link previews (WhatsApp, Facebook…) need the full address.
  def meta_image
    "#{request.base_url}#{DEFAULT_META['meta_image']}"
  end
end
