require "test_helper"

class EventsHelperTest < ActionView::TestCase
  setup do
    travel_to Date.new(2027, 1, 1)
    @event = create_event
  end

  test "with no guests yet, inviting is the next step" do
    steps = planning_steps(@event)

    assert_equal "Invite", steps.find { |step| step[:next] }[:label]
    assert_equal "0 people", steps.first[:detail]
  end

  test "the organizer's own participant doesn't count as a guest" do
    @event.participants.create!(name: "Organizer", user: @event.group.user)

    assert_equal "0 people", planning_steps(@event).first[:detail]
  end

  test "once every step has started, Make it final is next, even if not everyone answered" do
    @event.participants.create!(name: "Sam", submitted_at: Time.current)
    @event.participants.create!(name: "Priya")
    poll = @event.polls.build(question: "Which activity?", kind: :activities)
    poll.poll_options.build(activity: @event.activities.create!(title: "Bowling"))
    poll.poll_options.build(activity: @event.activities.create!(title: "Karaoke"))
    poll.save!

    steps = planning_steps(@event).index_by { |step| step[:label] }

    assert_equal :partial, steps["Answers"][:state]
    assert_equal "1 of 2", steps["Answers"][:detail]
    assert_equal :done, steps["Ideas"][:state]
    assert steps["Make it final"][:next]
    assert_equal 1, steps.values.count { |step| step[:next] }
  end
end
