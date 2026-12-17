require "test_helper"

class ActivitiesHelperTest < ActionView::TestCase
  test "an icon tile takes its category's tone and icon, and its size" do
    tile = Nokogiri::HTML.fragment(activity_icon_tile("escape_room", size: :sm)).at("span")

    assert_equal "icon-tile icon-tile--mint icon-tile--sm", tile["class"]
    assert_equal "Escape room", tile["title"]
    assert tile.at("svg")
  end

  test "an unknown or missing category shows the other tile" do
    [nil, "spaceflight"].each do |category|
      assert_includes activity_icon_tile(category), "icon-tile--violet"
      assert_includes activity_icon_tile(category), 'title="Other"'
    end
  end
end
