require "test_helper"

class ActivityTest < ActiveSupport::TestCase
  test "the published scope returns only published activities" do
    event = create_event
    bowling = event.activities.create!(title: "Bowling", published: true)
    event.activities.create!(title: "Karaoke", published: false)

    assert_equal [bowling], event.activities.published.to_a
  end
end
