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

  test "the category defaults to other and must be one of ours" do
    event = create_event

    assert_equal "other", event.activities.create!(title: "Bowling").category
    assert_not event.activities.new(title: "Bowling", category: "spaceflight").valid?
  end

  test "every category has a label, a hint for SideKick, an icon and a tone" do
    tones = %w[mint blue amber plum violet teal]
    Activity::CATEGORIES.each do |key, category|
      assert category[:label].present?, key
      assert category[:hint].present?, key
      assert_includes tones, category[:tone], key
      assert Rails.root.join("app/views/shared/icons/categories/_#{key}.html.erb").exist?, key
    end

    assert_includes Activity.category_guide, "escape_room: escape rooms"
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

  test "a guest suggests at most 5 ideas, and their ideas stay when they're removed" do
    event = create_event
    sam = event.participants.create!(name: "Sam")
    5.times { |n| event.activities.create!(title: "Idea #{n}", source: :guest, suggested_by: sam) }

    sixth = event.activities.new(title: "One more", source: :guest, suggested_by: sam)
    assert_not sixth.valid?
    assert_includes sixth.errors[:base], "You can suggest up to 5 ideas"

    sam.destroy
    assert_equal 5, event.activities.where(source: :guest, suggested_by_id: nil).count
  end
end
