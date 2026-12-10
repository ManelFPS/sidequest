require "test_helper"

class PollOptionTest < ActiveSupport::TestCase
  setup do
    @event = create_event
    @activities_poll = @event.polls.create!(question: "Which activity?", kind: :activities)
    @dates_poll = @event.polls.create!(question: "When?", kind: :dates)
  end

  test "an activities poll accepts a published activity from its own event" do
    bowling = @event.activities.create!(title: "Bowling", published: true)

    assert @activities_poll.poll_options.build(activity: bowling).valid?
  end

  test "an activities poll rejects unpublished activities and activities from other events" do
    draft = @event.activities.create!(title: "Karaoke")
    other_event = create_event(user: create_organizer(email: "other@example.com"))
    elsewhere = other_event.activities.create!(title: "Hike", published: true)

    assert_not @activities_poll.poll_options.build(activity: draft).valid?
    assert_not @activities_poll.poll_options.build(activity: elsewhere).valid?
  end

  test "an activities poll rejects date options" do
    option = @activities_poll.poll_options.build(starts_at: Time.zone.local(2027, 1, 15, 19))

    assert_not option.valid?
  end

  test "a dates poll only accepts times inside the planning period" do
    inside = @dates_poll.poll_options.build(starts_at: Time.zone.local(2027, 1, 15, 19))
    outside = @dates_poll.poll_options.build(starts_at: Time.zone.local(2027, 1, 25, 19))

    assert inside.valid?
    assert_not outside.valid?
    assert_includes outside.errors[:starts_at], "must be within the planning period"
  end
end
