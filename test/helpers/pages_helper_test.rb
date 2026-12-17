require "test_helper"

class PagesHelperTest < ActionView::TestCase
  test "the greeting follows the time of day" do
    assert_equal "Good morning", home_greeting(Time.zone.local(2027, 1, 1, 9))
    assert_equal "Good afternoon", home_greeting(Time.zone.local(2027, 1, 1, 15))
    assert_equal "Good evening", home_greeting(Time.zone.local(2027, 1, 1, 21))
    assert_equal "Good evening", home_greeting(Time.zone.local(2027, 1, 1, 2))
  end
end
