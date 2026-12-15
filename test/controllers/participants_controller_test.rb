require "test_helper"

class ParticipantsControllerTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Date.new(2027, 1, 1)
    @organizer = create_organizer
    @event = create_event(user: @organizer)
    @participant = @event.participants.create!(name: "Sam")
  end

  test "requires login" do
    post event_participants_path(@event), params: { participant: { name: "Kim" } }

    assert_redirected_to new_user_session_path
  end

  test "the organizer adds a participant, who gets a token" do
    sign_in @organizer

    assert_difference -> { @event.participants.count }, 1 do
      post event_participants_path(@event), params: { participant: { name: "Kim" } }
    end

    assert_redirected_to event_path(@event)
    assert @event.participants.find_by(name: "Kim").token.present?
  end

  test "another user cannot manage this event's participants" do
    intruder = create_organizer(email: "intruder@example.com")

    sign_in intruder
    assert_no_difference -> { Participant.count } do
      post event_participants_path(@event), params: { participant: { name: "Kim" } }
    end
    assert_response :not_found

    sign_in intruder # a 404 response doesn't persist the login cookie
    assert_no_difference -> { Participant.count } do
      delete event_participant_path(@event, @participant)
    end
    assert_response :not_found
  end

  test "the organizer edits a participant" do
    sign_in @organizer

    get edit_event_participant_path(@event, @participant)
    assert_response :success

    patch event_participant_path(@event, @participant), params: { participant: { name: "Samantha" } }
    assert_equal "Samantha", @participant.reload.name
  end

  test "the organizer revokes and regenerates an invite link" do
    sign_in @organizer
    old_token = @participant.token

    patch revoke_access_event_participant_path(@event, @participant)
    assert @participant.reload.access_revoked?

    patch regenerate_access_event_participant_path(@event, @participant)
    @participant.reload
    refute @participant.access_revoked?
    refute_equal old_token, @participant.token
  end

  test "the organizer removes a participant and their dates" do
    @participant.availabilities.create!(available_on: Date.new(2027, 1, 12))
    sign_in @organizer

    assert_difference -> { Availability.count }, -1 do
      delete event_participant_path(@event, @participant)
    end
    refute Participant.exists?(@participant.id)
  end

  test "participants cannot be added or removed once the event is finalized" do
    @event.update_column(:status, Event.statuses[:finalized])
    sign_in @organizer

    post event_participants_path(@event), params: { participant: { name: "Kim" } }
    assert_redirected_to event_path(@event)
    refute @event.participants.exists?(name: "Kim")

    delete event_participant_path(@event, @participant)
    assert_redirected_to event_path(@event)
    assert Participant.exists?(@participant.id)
  end

  test "the organizer copies the guest list of another event in the group" do
    next_event = @event.group.events.create!(name: "Next trip", earliest_date: Date.new(2027, 2, 1),
                                             latest_date: Date.new(2027, 2, 5))
    sign_in @organizer

    get event_path(next_event)
    assert_select "form[action=?] select option", copy_event_participants_path(next_event), text: "Weekend trip"

    post copy_event_participants_path(next_event), params: { from_event_id: @event.id }

    assert_redirected_to event_path(next_event)
    assert_equal ["Sam"], next_event.participants.pluck(:name)
    follow_redirect!
    assert_select ".alert", text: /Added Sam from Weekend trip/
  end

  test "there's nothing to copy from without another event with guests" do
    sign_in @organizer

    get event_path(@event)

    assert_select "form[action=?]", copy_event_participants_path(@event), count: 0
  end

  test "guests can't be copied from another group's event, or into a finalized event" do
    other_event = create_event(user: create_organizer(email: "other@example.com"))
    other_event.participants.create!(name: "Stranger")
    next_event = @event.group.events.create!(name: "Next trip", earliest_date: Date.new(2027, 2, 1),
                                             latest_date: Date.new(2027, 2, 5))
    sign_in @organizer

    post copy_event_participants_path(next_event), params: { from_event_id: other_event.id }
    assert_response :not_found

    next_event.update_column(:status, Event.statuses[:finalized])
    sign_in @organizer # the 404 page above doesn't keep the session
    post copy_event_participants_path(next_event), params: { from_event_id: @event.id }
    assert_redirected_to event_path(next_event)
    assert_empty next_event.participants
  end

  test "the organizer joins their own event once, then votes like a guest" do
    bowling = @event.activities.create!(title: "Bowling")
    karaoke = @event.activities.create!(title: "Karaoke")
    poll = @event.polls.build(question: "Which activity?", kind: :activities)
    bowling_option = poll.poll_options.build(activity: bowling)
    poll.poll_options.build(activity: karaoke)
    poll.save!
    sign_in @organizer

    assert_difference -> { @event.participants.count }, 1 do
      post join_event_participants_path(@event)
      post join_event_participants_path(@event) # a second click reuses the same participant
    end

    me = @event.participants.find_by!(user: @organizer)
    assert_equal "Organizer", me.name

    post guests_event_poll_response_path(@event, poll), params: { poll_response: {
      none_of_the_above: "0",
      poll_choices_attributes: { "0" => { poll_option_id: bowling_option.id, rank: "1" } }
    } }
    assert_equal [bowling_option], poll.response_for(me).poll_choices.map(&:poll_option)

    get event_path(@event)
    assert_select "span", "(you)"
  end

  test "another user cannot join someone else's event" do
    sign_in create_organizer(email: "intruder@example.com")

    assert_no_difference -> { Participant.count } do
      post join_event_participants_path(@event)
    end
    assert_response :not_found
  end

  test "the organizer cannot join once the event is finalized" do
    @event.update_column(:status, Event.statuses[:finalized])
    sign_in @organizer

    assert_no_difference -> { Participant.count } do
      post join_event_participants_path(@event)
    end
    assert_redirected_to event_path(@event)
  end

  test "an organizer who joined in can still open their page to reply once the event is finalized" do
    sign_in @organizer
    post join_event_participants_path(@event)
    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))

    get event_path(@event)
    assert_select "form[action=?] button", join_event_participants_path(@event), text: "My reply: am I coming?"

    assert_no_difference -> { Participant.count } do
      post join_event_participants_path(@event)
    end
    assert_redirected_to guests_event_participant_path(@event)
  end

  test "invite links can still be regenerated once the event is finalized" do
    @event.update_column(:status, Event.statuses[:finalized])
    sign_in @organizer
    old_token = @participant.token

    patch regenerate_access_event_participant_path(@event, @participant)

    refute_equal old_token, @participant.reload.token
  end
end
