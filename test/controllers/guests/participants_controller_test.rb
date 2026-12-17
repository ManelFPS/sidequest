require "test_helper"

class Guests::ParticipantsControllerTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Date.new(2027, 1, 1)
    @event = create_event
    @participant = @event.participants.create!(name: "Sam")
  end

  test "without a guest session you are sent away" do
    get edit_guests_event_participant_path(@event)

    assert_redirected_to root_path
  end

  test "a guest saves preferences and available dates" do
    post guest_invitation_path(token: @participant.token)

    patch guests_event_participant_path(@event), params: { participant: {
      name: "Sam", budget: 80, preferences: "Vegetarian",
      available_dates: "2027-01-11, 2027-01-15"
    } }

    assert_redirected_to guests_event_participant_path(@event)
    @participant.reload
    assert @participant.submitted?
    assert_equal 80, @participant.budget
    assert_equal [ Date.new(2027, 1, 11), Date.new(2027, 1, 15) ], @participant.availabilities.map(&:available_on)
  end

  test "saving the form goes straight to the first poll still to vote on" do
    poll = @event.polls.build(question: "Which activity?", kind: :activities)
    poll.poll_options.build(activity: @event.activities.create!(title: "Bowling"))
    poll.poll_options.build(activity: @event.activities.create!(title: "Karaoke"))
    poll.save!
    post guest_invitation_path(token: @participant.token)

    patch guests_event_participant_path(@event), params: { participant: { name: "Sam", budget: 30 } }

    assert_redirected_to new_guests_event_poll_response_path(@event, poll)
  end

  test "the guest page shows the polls before the guest's answers" do
    poll = @event.polls.build(question: "Which activity?", kind: :activities)
    poll.poll_options.build(activity: @event.activities.create!(title: "Bowling"))
    poll.poll_options.build(activity: @event.activities.create!(title: "Karaoke"))
    poll.save!
    post guest_invitation_path(token: @participant.token)

    get guests_event_participant_path(@event)

    assert_select "h1", "Weekend trip" # the event's name as the page title
    assert_operator response.body.index("Which activity?"), :<, response.body.index("Your response")
  end

  test "a guest can remove a saved date" do
    @participant.availabilities.create!(available_on: Date.new(2027, 1, 11))
    post guest_invitation_path(token: @participant.token)

    patch guests_event_participant_path(@event), params: { participant: {
      available_dates: ""
    } }

    assert_empty @participant.availabilities.reload
  end

  test "a date outside the planning window is not saved" do
    post guest_invitation_path(token: @participant.token)

    patch guests_event_participant_path(@event), params: { participant: {
      available_dates: "2027-01-25"
    } }

    assert_response :unprocessable_entity
    assert_empty @participant.availabilities.reload
  end

  test "a guest session for one event does not open another event" do
    other_event = create_event(user: create_organizer(email: "other@example.com"))
    post guest_invitation_path(token: @participant.token)

    get edit_guests_event_participant_path(other_event)

    assert_redirected_to root_path
  end

  test "revoking access ends an open guest session" do
    post guest_invitation_path(token: @participant.token)
    @participant.revoke_access!

    get edit_guests_event_participant_path(@event)

    assert_redirected_to root_path
  end

  test "a new link logs out the guest session using the old token" do
    post guest_invitation_path(token: @participant.token)
    @participant.regenerate_access!

    get edit_guests_event_participant_path(@event)

    assert_redirected_to root_path
  end

  test "a guest cannot change their response once the event is finalized" do
    @event.update_column(:status, Event.statuses[:finalized])
    post guest_invitation_path(token: @participant.token)

    get edit_guests_event_participant_path(@event)
    assert_redirected_to guests_event_participant_path(@event)

    patch guests_event_participant_path(@event), params: { participant: { budget: 99 } }
    assert_redirected_to guests_event_participant_path(@event)
    assert_nil @participant.reload.budget
  end

  test "a guest sees the final plan and who's coming once the event is finalized" do
    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))
    post guest_invitation_path(token: @participant.token)

    get guests_event_participant_path(@event)

    assert_response :success
    assert_match "Bowling", response.body
    assert_select "h5", "Who's coming"
    assert_select "a", text: "Edit my response", count: 0
    assert_select "h5", text: "Your response", count: 0
  end

  test "a guest replies to the final plan and can change their reply" do
    finalize_event
    post guest_invitation_path(token: @participant.token)

    get guests_event_participant_path(@event)
    assert_select "h5", "Are you coming?"

    patch rsvp_guests_event_participant_path(@event), params: { rsvp: "going" }
    assert_redirected_to guests_event_participant_path(@event)
    follow_redirect!
    assert_match "Thanks! You&#39;re going.", response.body
    assert_match "Going (1)", response.body
    assert @participant.reload.rsvp_going?

    patch rsvp_guests_event_participant_path(@event), params: { rsvp: "not_going" }
    assert @participant.reload.rsvp_not_going?
  end

  test "a guest who wasn't free that day can still reply going" do
    @participant.availabilities.create!(available_on: Date.new(2027, 1, 12))
    finalize_event
    post guest_invitation_path(token: @participant.token)

    patch rsvp_guests_event_participant_path(@event), params: { rsvp: "going" }

    assert @participant.reload.rsvp_going?
  end

  test "replies are refused before the plan is final, and odd values are ignored" do
    post guest_invitation_path(token: @participant.token)

    patch rsvp_guests_event_participant_path(@event), params: { rsvp: "going" }
    assert_redirected_to guests_event_participant_path(@event)
    assert_equal "You can reply once the plan is final.", flash[:alert]

    finalize_event
    patch rsvp_guests_event_participant_path(@event), params: { rsvp: "definitely" }
    assert_equal "Your reply couldn't be saved. Please try again.", flash[:alert]
    assert_nil @participant.reload.rsvp
  end

  test "replying needs the guest's own session" do
    finalize_event

    patch rsvp_guests_event_participant_path(@event), params: { rsvp: "going" }

    assert_redirected_to root_path
    assert_nil @participant.reload.rsvp
  end

  private

  def finalize_event
    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))
  end
end
