require "test_helper"
# turbo-rails only adds this helper once Action Cable has loaded, which isn't
# guaranteed in every parallel test worker: include it ourselves.
require "turbo/broadcastable/test_helper"

class ActivityTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper

  test "a new activity refreshes the SideKick chat's activities card" do
    event = create_event
    chat = AiChat.create!(event: event)

    broadcasts = capture_turbo_stream_broadcasts(chat) do
      event.activities.create!(title: "Bowling", price: 12)
    end

    assert_equal 1, broadcasts.size
    broadcast = broadcasts.first
    assert_equal "replace", broadcast["action"]
    assert_equal "sidekick_activities", broadcast["target"]
    assert_includes broadcast.to_html, "Bowling"
  end

  test "a new activity doesn't need a SideKick chat" do
    event = create_event

    assert_nothing_raised { event.activities.create!(title: "Bowling") }
  end
  test "the published scope returns only published activities" do
    event = create_event
    bowling = event.activities.create!(title: "Bowling", published: true)
    event.activities.create!(title: "Karaoke", published: false)

    assert_equal [bowling], event.activities.published.to_a
  end
end
