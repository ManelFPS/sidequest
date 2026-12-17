# Pixel art drawn from the text files in config/pixel_art: one character per pixel.
# "." is empty, "#" takes the text colour, and any letter gets the class "px-<letter>",
# coloured in components/_sidebar_world.scss. Edit a file to change the drawing.
module PixelArtHelper
  PIXEL_SIZE = 3 # screen pixels per drawn pixel, the same for everything in the sidebar

  def pixel_art(name, css_class: nil)
    rows = Rails.root.join("config/pixel_art/#{name}.txt").readlines(chomp: true)
    width = rows.map(&:length).max

    tag.svg(width: width * PIXEL_SIZE, height: rows.size * PIXEL_SIZE, viewBox: "0 0 #{width} #{rows.size}",
            class: ["pixel-art", css_class], 'shape-rendering': "crispEdges", 'aria-hidden': true) do
      safe_join(pixel_paths(rows).map { |pixel, path| tag.path(d: path, class: ("px-#{pixel}" unless pixel == "#")) })
    end
  end

  private

  # One path per colour. Neighbouring pixels of a colour are drawn as one strip.
  def pixel_paths(rows)
    rows.each_with_index.with_object({}) do |(row, y), paths|
      row.chars.each_with_index.chunk_while { |(a, _), (b, _)| a == b }.each do |strip|
        pixel, x = strip.first
        next if pixel == "."

        (paths[pixel] ||= +"") << "M#{x} #{y}h#{strip.size}v1h-#{strip.size}z"
      end
    end
  end
end
