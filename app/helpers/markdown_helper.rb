# app/helpers/markdown_helper.rb
module MarkdownHelper
  def render_markdown(text)
    renderer = Redcarpet::Render::HTML.new(
      filter_html: true, # ignore any raw HTML the AI writes
      hard_wrap: true,
      safe_links_only: true
    )
    markdown = Redcarpet::Markdown.new(
      renderer,
      autolink: true,
      tables: true,
      fenced_code_blocks: true,
      strikethrough: true,
      no_intra_emphasis: true
    )
    sanitize(markdown.render(text.to_s))
  end
end
