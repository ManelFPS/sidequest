require "test_helper"
require Rails.root.join("db/seeds/demo_data").to_s

# The demo dataset (db/seeds.rb and `bin/rails demo:reset`) must keep working as the models change.
class DemoDataTest < ActiveSupport::TestCase
  test "builds 6 groups and 12 events at every stage, the live one in SideQuest Crew, and can be rerun" do
    user = create_organizer(email: "demo@example.com")
    other_event = create_event # another organizer's data must be left alone

    DemoData.reset!(user)
    demo = DemoData.reset!(user) # rerunning rebuilds instead of duplicating

    assert_equal 6, user.groups.count
    assert_equal({ "collecting" => 5, "finalized" => 2, "completed" => 5 }, user.events.group(:status).count)
    assert_equal ["USD"], user.events.distinct.pluck(:currency)
    assert Event.exists?(other_event.id)

    crew = user.groups.find_by!(name: "SideQuest Crew")
    live = demo.live_event
    assert_equal crew, live.group
    assert_equal [3, 4], [live.participants.submitted.count, live.participants.count]
    assert_equal ["Nicole"], live.waiting_on.keys.map(&:name) # the organizer's own answers don't count
    assert live.participants.exists?(user: user) # the organizer joined in and voted
    assert_equal [3, 3], live.polls.map { |poll| poll.poll_responses.count }
    assert_equal "Escape room at The Escape Game", live.suggested_plan[:activity].title
    # Group cards show the newest quest, and Home the most recently active groups first:
    # the Crew must show the live quest, not the karaoke night, and come first.
    assert_equal live, crew.events.max_by(&:created_at)
    assert_equal crew, user.groups.max_by { |group| group.events.maximum(:created_at) }

    # A new event made live in the Crew can copy the team from the karaoke night (or the live event).
    new_event = crew.events.create!(name: "Live", earliest_date: Date.current + 3, latest_date: Date.current + 9)
    assert_includes new_event.guest_list_sources, demo.shown_event
    assert_equal %w[Nicole Duc Mujtaba], new_event.copy_guests_from(demo.shown_event).map(&:name)

    shown = demo.shown_event
    assert shown.completed?
    assert shown.scheduled_at.past?
    assert_equal [4, 4.5], [shown.ratings_count, shown.average_rating]
  end
end
