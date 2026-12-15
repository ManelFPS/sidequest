require "test_helper"

class EventTest < ActiveSupport::TestCase
  test "attendance groups active participants by their reply to the final plan" do
    travel_to Date.new(2027, 1, 1)
    event = finalized_event
    ana, ben, cy, dee = %w[Ana Ben Cy Dee].map { |name| event.participants.create!(name: name) }
    ana.update!(rsvp: :going)
    ben.update!(rsvp: :maybe)
    cy.update!(rsvp: :not_going)
    event.participants.create!(name: "Eve", access_revoked_at: Time.current).update!(rsvp: :going)

    attendance = event.attendance

    assert_equal [ana], attendance[:going]
    assert_equal [ben], attendance[:maybe]
    assert_equal [cy], attendance[:not_going]
    assert_equal [dee], attendance[:no_reply]
  end

  test "selectable dates are the planning window, starting today once it has begun" do
    travel_to Date.new(2027, 1, 1)
    event = create_event

    assert_equal Date.new(2027, 1, 10)..Date.new(2027, 1, 20), event.selectable_dates

    travel_to Date.new(2027, 1, 15)
    assert_equal Date.new(2027, 1, 15)..Date.new(2027, 1, 20), event.selectable_dates
  end

  test "free counts only count active participants" do
    travel_to Date.new(2027, 1, 1)
    event = create_event
    event.participants.create!(name: "Ana").availabilities.create!(available_on: Date.new(2027, 1, 15))
    ben = event.participants.create!(name: "Ben")
    ben.availabilities.create!(available_on: Date.new(2027, 1, 15))
    ben.availabilities.create!(available_on: Date.new(2027, 1, 12))
    revoked = event.participants.create!(name: "Eve", access_revoked_at: Time.current)
    revoked.availabilities.create!(available_on: Date.new(2027, 1, 15))

    assert_equal({ Date.new(2027, 1, 15) => 2, Date.new(2027, 1, 12) => 1 }, event.free_counts)
  end

  test "reopening clears only the RSVP replies and reopens voting with every vote kept" do
    travel_to Date.new(2027, 1, 1)
    event = create_event
    ana = event.participants.create!(name: "Ana")
    bowling = event.activities.create!(title: "Bowling")
    karaoke = event.activities.create!(title: "Karaoke")
    poll = event.polls.build(question: "Which?", kind: :activities)
    options = [bowling, karaoke].map { |activity| poll.poll_options.build(activity: activity) }
    poll.save!
    poll.poll_responses.create!(participant: ana,
                                poll_choices_attributes: [{
                                  poll_option_id: options.first.id, rank: 1
                                }])
    event.update!(status: :finalized, selected_activity: bowling, scheduled_at: Time.zone.local(2027, 1, 15, 19))
    ana.update!(rsvp: :going)

    event.reopen!

    assert event.reload.collecting?
    assert_nil ana.reload.rsvp
    assert_equal bowling, event.selected_activity
    assert_equal Time.zone.local(2027, 1, 15, 19), event.scheduled_at
    assert_equal 1, poll.poll_responses.count
    assert poll.reload.open?
  end

  test "finalizing refuses a time in the past, but a finalized event stays savable once its day has passed" do
    travel_to Time.zone.local(2027, 1, 12, 18)
    event = create_event
    bowling = event.activities.create!(title: "Bowling")

    refute event.update(status: :finalized, selected_activity: bowling, scheduled_at: Time.zone.local(2027, 1, 12, 10))
    assert_includes event.errors[:scheduled_at], "can't be in the past"

    assert event.update(status: :finalized, selected_activity: bowling, scheduled_at: Time.zone.local(2027, 1, 12, 20))

    travel_to Time.zone.local(2027, 1, 20)
    assert event.update(name: "Bowling night")
  end

  private

  # Skips the final-plan validations, like the controller tests do.
  def finalized_event(event = create_event)
    activity = event.activities.create!(title: "Bowling")
    event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                         scheduled_at: Time.zone.local(2027, 1, 15, 19))
    event
  end

  test "waiting_on: who hasn't answered or voted, without revoked people or the organizer" do
    organizer = create_organizer
    event = create_event(user: organizer)
    poll = event.polls.build(question: "Where?", kind: :activities)
    %w[Bowling Karaoke].each { |title| poll.poll_options.build(activity: event.activities.create!(title: title)) }
    poll.save!

    sam = event.participants.create!(name: "Sam")
    ana = event.participants.create!(name: "Ana", submitted_at: Time.current)
    done = event.participants.create!(name: "Bo", submitted_at: Time.current)
    poll.poll_responses.create!(participant: done, none_of_the_above: true)
    event.participants.create!(name: "Gone", access_revoked_at: Time.current)
    event.participants.create!(name: "Me", user: organizer)

    assert_equal({ sam => [:answer, poll], ana => [poll] }, event.waiting_on)
  end

  test "copy_guests_from: names only, new links; skips revoked, the organizer and names already here" do
    organizer = create_organizer
    old = create_event(user: organizer)
    sam = old.participants.create!(name: "Sam", budget: 30, submitted_at: Time.current, available_dates: "2027-01-12")
    old.participants.create!(name: "ana")
    old.participants.create!(name: "Gone", access_revoked_at: Time.current)
    old.participants.create!(name: "Me", user: organizer)
    new_event = old.group.events.create!(name: "Next", earliest_date: Date.new(2027, 2, 1),
                                         latest_date: Date.new(2027, 2, 5))
    new_event.participants.create!(name: "Ana")

    copied = new_event.copy_guests_from(old)

    assert_equal ["Sam"], copied.map(&:name)
    assert_not_equal sam.token, copied.first.token
    assert_nil copied.first.budget
    assert_not copied.first.submitted?
    assert_empty copied.first.availabilities
    assert_equal [old], new_event.guest_list_sources.to_a
  end

  test "a finalized event is completed from the day after its plan" do
    event = finalized_event

    travel_to(Time.zone.local(2027, 1, 15, 23, 59)) { event.complete_if_past! }
    assert event.reload.finalized?

    travel_to(Time.zone.local(2027, 1, 16, 0, 1)) { event.complete_if_past! }
    assert event.reload.completed?
  end

  test "an open event is never completed, and complete_past! only touches its scope" do
    open_event = create_event
    mine = finalized_event(open_event.group.events.create!(name: "Mine", earliest_date: Date.new(2027, 1, 10),
                                                           latest_date: Date.new(2027, 1, 20)))
    theirs = finalized_event(create_event(user: create_organizer(email: "other@example.com")))

    travel_to(Time.zone.local(2027, 2, 1)) do
      open_event.complete_if_past!
      open_event.group.user.events.complete_past!
    end

    assert open_event.reload.collecting?
    assert mine.reload.completed?
    assert theirs.reload.finalized?
  end

  test "ratings: average, count and comments without names, revoked people left out" do
    event = finalized_event
    event.update_columns(status: Event.statuses[:completed])
    event.participants.create!(name: "Sam").update!(rating: 5, rating_comment: "Loved it")
    event.participants.create!(name: "Ana").update!(rating: 4)
    gone = event.participants.create!(name: "Gone")
    gone.update!(rating: 1, rating_comment: "Meh")
    gone.revoke_access!

    assert_equal 4.5, event.average_rating
    assert_equal 2, event.ratings_count
    assert_equal [[5, "Loved it"]], event.rating_comments
  end
end
