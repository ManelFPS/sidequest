require "test_helper"

class ParticipantTest < ActiveSupport::TestCase
  setup do
    travel_to Date.new(2027, 1, 1)
    @event = create_event
  end

  test "gets a secure random token on create" do
    participant = @event.participants.create!(name: "Sam")

    assert_equal 24, participant.token.length
    assert_match(/\A[1-9A-HJ-NP-Za-km-z]+\z/, participant.token) # base58
    refute_equal participant.token, @event.participants.create!(name: "Kim").token
  end

  test "regenerate_access! replaces the token and restores access" do
    participant = @event.participants.create!(name: "Sam")
    participant.revoke_access!
    old_token = participant.token

    participant.regenerate_access!

    refute_equal old_token, participant.reload.token
    refute participant.access_revoked?
    assert_equal 1, participant.access_version
  end

  test "requires a name and a non-negative budget" do
    participant = @event.participants.build(name: "", budget: -5)

    refute participant.valid?
    assert participant.errors[:name].any?
    assert participant.errors[:budget].any?
  end

  test "rejects the same date twice in one submission" do
    participant = @event.participants.build(
      name: "Sam",
      availabilities_attributes: [{ available_on: "2027-01-12" }, { available_on: "2027-01-12" }]
    )

    refute participant.valid?
    assert_includes participant.errors[:base], "You picked the same date more than once"
  end

  test "saves availabilities through nested attributes, ignoring blank rows" do
    participant = @event.participants.create!(
      name: "Sam",
      availabilities_attributes: [{ available_on: "2027-01-14" }, { available_on: "2027-01-12" },
                                  { available_on: "" }]
    )

    assert_equal [Date.new(2027, 1, 12), Date.new(2027, 1, 14)], participant.availabilities.reload.map(&:available_on)
  end

  test "available dates from the calendar add new days, drop unpicked ones and keep the rest" do
    participant = @event.participants.create!(name: "Sam", available_dates: "2027-01-12, 2027-01-14")
    kept = participant.availabilities.find_by(available_on: Date.new(2027, 1, 14))

    participant.update!(available_dates: "2027-01-14, 2027-01-16, not-a-date")

    assert_equal [Date.new(2027, 1, 14), Date.new(2027, 1, 16)], participant.availabilities.reload.map(&:available_on)
    assert_includes participant.availabilities, kept
    assert_equal "2027-01-14, 2027-01-16", participant.available_dates
  end

  test "a picked day outside the planning window makes the participant invalid" do
    participant = @event.participants.build(name: "Sam", available_dates: "2027-01-12, 2027-01-25")

    refute participant.valid?
  end

  test "an RSVP is only accepted once the plan is final, and can be changed" do
    participant = @event.participants.create!(name: "Sam")

    refute participant.update(rsvp: :going)
    assert_includes participant.errors[:rsvp], "can only be given once the plan is final"

    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))
    participant.reload

    assert participant.update(rsvp: :going)
    assert participant.update(rsvp: :not_going)
    assert participant.rsvp_not_going?
  end

  test "a rating is 1 to 5, only once the event is completed, and not from people who couldn't make it" do
    event = @event
    activity = event.activities.create!(title: "Bowling")
    event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                         scheduled_at: Time.zone.local(2027, 1, 15, 20))
    participant = event.participants.create!(name: "Sam")

    assert_not participant.update(rating: 4), "rated before the event happened"

    event.update_columns(status: Event.statuses[:completed])
    participant.reload
    assert participant.update(rating: 4, rating_comment: "Fun")
    assert_not participant.update(rating: 6)
    assert_not participant.update(rating: 3, rating_comment: "x" * 501)

    no_show = event.participants.create!(name: "Ana")
    no_show.update_columns(rsvp: Participant.rsvps[:not_going])
    assert_not no_show.update(rating: 2)
  end
end
