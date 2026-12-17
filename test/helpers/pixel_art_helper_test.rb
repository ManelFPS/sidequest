require "test_helper"

class PixelArtHelperTest < ActionView::TestCase
  test "every drawing is a full rectangle and renders" do
    files = Rails.root.glob("config/pixel_art/*.txt")
    assert files.any?

    files.each do |file|
      assert_equal 1, file.readlines(chomp: true).map(&:length).uniq.size, "#{file.basename} has uneven rows"
      assert_match "<path", pixel_art(file.basename(".txt"))
    end
  end

  test "pixels become strips, and letters get a colour class" do
    svg = Nokogiri::HTML5.fragment(pixel_art("world_moon")).at("svg")

    assert_equal "0 0 11 11", svg["viewBox"]
    assert_equal "true", svg["aria-hidden"]
    assert svg.at("path:not([class])")["d"].start_with?("M3 0h5v1h-5z")
    assert svg.at("path.px-o")
  end
end
