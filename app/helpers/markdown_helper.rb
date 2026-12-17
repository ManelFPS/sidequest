# app/helpers/markdown_helper.rb
module MarkdownHelper
  def render_markdown(text)
    renderer = Redcarpet::Render::HTML.new(
      filter_html: true, # ignore any raw HTML the AI writes
      hard_wrap: true,
      safe_links_only: true,
      no_images: true # guests' answers reach the prompt: an injected image would load by itself
                      # and could send their data to another site. Images stay plain text.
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
