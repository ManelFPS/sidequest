require "test_helper"
# turbo-rails only adds this helper once Action Cable has loaded, which isn't
# guaranteed in every parallel test worker: include it ourselves.
require "turbo/broadcastable/test_helper"

class ActivityTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper

  # The SideKick chat page also listens to the event's stream (#87).
  test "a new activity refreshes the SideKick chat's activities card" do
    event = create_event
    AiChat.create!(event: event)

    broadcasts = capture_turbo_stream_broadcasts(event) do
      event.activities.create!(title: "Bowling", price: 12)
    end

    broadcast = broadcasts.find { |b| b["target"] == "sidekick_activities" }
    assert broadcast, "no update for the SideKick activities card"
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

  test "a booking link gets https:// when typed without it, and must be a web link" do
    activity = create_event.activities.create!(title: "Bowling", booking_url: "  bowling.pt/book ")
    assert_equal "https://bowling.pt/book", activity.booking_url

    activity.update!(booking_url: "")
    assert_nil activity.booking_url

    ["javascript:alert(1)", "ftp://files.example.com/x", "https://"].each do |url|
      assert_not activity.update(booking_url: url), url
    end
  end
end
