require "test_helper"
require Rails.root.join("db/seeds/demo_data").to_s

# The demo dataset (db/seeds.rb and `bin/rails demo:reset`) must keep working as the models change.
class DemoDataTest < ActiveSupport::TestCase
  test "builds 6 groups and 11 events at every stage, the live quest in Le Wagon Crew, and can be rerun" do
    user = create_organizer(email: "demo@example.com")
    other_event = create_event # another organizer's data must be left alone

    DemoData.reset!(user)
    demo = DemoData.reset!(user) # rerunning rebuilds instead of duplicating

    assert_equal 6, user.groups.count
    assert_equal({ "collecting" => 5, "finalized" => 2, "completed" => 4 }, user.events.group(:status).count)
    assert_equal ["USD"], user.events.distinct.pluck(:currency)
    assert Event.exists?(other_event.id)

    # The live quest: the only one in its group (we haven't used SideQuest as a group yet), the
    # story's fixed week, the team invited and nothing else filled in.
    crew = user.groups.find_by!(name: "Le Wagon Crew")
    live = demo.live_event
    assert_equal [live], crew.events.to_a
    assert_equal "Same Crew, Bigger Apple", live.name
    assert_equal [Date.new(2027, 1, 11), Date.new(2027, 1, 17)], [live.earliest_date, live.latest_date]
    assert_equal "New York", live.location # read by SideKick, not shown
    assert_equal %w[Nicole Duc Mujtaba], live.participants.order(:created_at).map(&:name)
    assert_equal 0, live.participants.submitted.count
    assert_not live.participants.exists?(user: user) # the organizer joins in live
    assert_equal [0, 0], [live.activities.count, live.polls.count]

    # Home shows the most recently active groups first: the Crew must come first.
    assert_equal crew, user.groups.max_by { |group| group.events.maximum(:created_at) }

    # Every other group shows a planning, finalized or completed quest, as before.
    completed = user.events.completed.find_by!(name: "Wine & 'Piranesi'")
    assert completed.scheduled_at.past?
    assert completed.ratings_count.positive?
  end
end
