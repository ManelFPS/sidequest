require "test_helper"
require Rails.root.join("db/seeds/demo_data").to_s

# The demo dataset (db/seeds.rb and `bin/rails demo:reset`) must keep working as the models change.
class DemoDataTest < ActiveSupport::TestCase
  test "builds 6 groups and 12 events at every stage, and can be rerun" do
    user = create_organizer(email: "demo@example.com")
    other_event = create_event # another organizer's data must be left alone

    DemoData.reset!(user)
    demo = DemoData.reset!(user) # rerunning rebuilds instead of duplicating

    assert_equal 6, user.groups.count
    assert_equal({ "collecting" => 5, "finalized" => 2, "completed" => 5 }, user.events.group(:status).count)
    assert_equal ["USD"], user.events.distinct.pluck(:currency)
    assert Event.exists?(other_event.id)

    live = demo.live_event
    assert_equal [3, 4], [live.participants.submitted.count, live.participants.count]
    assert_equal ["Priya"], live.waiting_on.keys.map(&:name)
    assert_equal "Escape room at The Escape Game", live.suggested_plan[:activity].title

    shown = demo.shown_event
    assert shown.completed?
    assert shown.scheduled_at.past?
    assert_equal [4, 4.5], [shown.ratings_count, shown.average_rating]
  end
end
