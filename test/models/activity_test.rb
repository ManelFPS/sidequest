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

  test "the category defaults to other and must be one we have a picture for" do
    event = create_event

    assert_equal "other", event.activities.create!(title: "Bowling").category
    assert_not event.activities.new(title: "Bowling", category: "spaceflight").valid?
  end

  test "every category has a label, a hint for SideKick and a drawing that exists" do
    Activity::CATEGORIES.each do |key, category|
      assert category[:label].present?, key
      assert category[:hint].present?, key
      assert Rails.root.join("app/assets/images", category[:picture]).exist?, key
    end

    assert_includes Activity.category_guide, "music: concerts, karaoke"
  end
end
