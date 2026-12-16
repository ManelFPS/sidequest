require "test_helper"

class Guests::PollResponsesControllerTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Date.new(2027, 1, 1)
    @event = create_event
    @bowling = @event.activities.create!(title: "Bowling")
    @karaoke = @event.activities.create!(title: "Karaoke")
    @poll = @event.polls.build(question: "Which activity?", kind: :activities)
    @bowling_option = @poll.poll_options.build(activity: @bowling)
    @karaoke_option = @poll.poll_options.build(activity: @karaoke)
    @poll.save!
    @participant = @event.participants.create!(name: "Sam")
  end

  test "a guest ranks the options, then changes their vote" do
    open_invite
    get new_guests_event_poll_response_path(@event, @poll)
    assert_select "button[data-ranking-target=option]", 2

    post guests_event_poll_response_path(@event, @poll), params: { poll_response: {
      none_of_the_above: "0",
      poll_choices_attributes: {
        "0" => { poll_option_id: @bowling_option.id, rank: "1" },
        "1" => { poll_option_id: @karaoke_option.id, rank: "2" }
      }
    } }

    assert_redirected_to guests_event_participant_path(@event)
    ballot = @poll.response_for(@participant)
    assert_equal [@bowling_option, @karaoke_option], ballot.poll_choices.map(&:poll_option)

    # Bowling tapped off, Karaoke becomes the favourite.
    bowling_choice, karaoke_choice = ballot.poll_choices.to_a
    patch guests_event_poll_response_path(@event, @poll), params: { poll_response: {
      none_of_the_above: "0",
      poll_choices_attributes: {
        "0" => { id: bowling_choice.id, poll_option_id: @bowling_option.id, rank: "" },
        "1" => { id: karaoke_choice.id, poll_option_id: @karaoke_option.id, rank: "1" }
      }
    } }

    assert_equal [@karaoke_option], ballot.reload.poll_choices.map(&:poll_option)
    follow_redirect!
    assert_select "a", "Change my vote"
  end

  test "after a vote the guest goes on to the next poll, then back to their page when all is done" do
    date_poll = @event.polls.build(question: "When?", kind: :dates)
    date_poll.poll_options.build(starts_at: Time.zone.local(2027, 1, 15, 19))
    date_poll.poll_options.build(starts_at: Time.zone.local(2027, 1, 16, 19))
    date_poll.save!
    open_invite

    post guests_event_poll_response_path(@event, @poll), params: { poll_response: { none_of_the_above: "1" } }
    assert_redirected_to new_guests_event_poll_response_path(@event, date_poll)

    post guests_event_poll_response_path(@event, date_poll), params: { poll_response: { none_of_the_above: "1" } }
    assert_redirected_to guests_event_participant_path(@event)
    assert_match "All done", flash[:notice]
  end

  test "a date poll ballot flags days the guest said they're busy" do
    date_poll = @event.polls.build(question: "When?", kind: :dates)
    date_poll.poll_options.build(starts_at: Time.zone.local(2027, 1, 15, 19))
    date_poll.poll_options.build(starts_at: Time.zone.local(2027, 1, 16, 19))
    date_poll.save!
    @participant.availabilities.create!(available_on: Date.new(2027, 1, 15))
    open_invite

    get new_guests_event_poll_response_path(@event, date_poll)

    assert_select "small", text: "You said you're busy that day", count: 1
  end

  test "without a guest session you are sent away" do
    get new_guests_event_poll_response_path(@event, @poll)

    assert_redirected_to root_path
  end

  test "voting is closed once the event is finalized" do
    @event.update!(status: :finalized, selected_activity: @bowling,
                   scheduled_at: Time.zone.local(2027, 1, 15, 19))
    open_invite

    get new_guests_event_poll_response_path(@event, @poll)

    assert_redirected_to guests_event_participant_path(@event)
  end

  test "a guest can't open a poll from another event" do
    other_event = create_event(user: create_organizer(email: "other@example.com"))
    hike = other_event.activities.create!(title: "Hike")
    swim = other_event.activities.create!(title: "Swim")
    other_poll = other_event.polls.build(question: "Which?", kind: :activities)
    other_poll.poll_options.build(activity: hike)
    other_poll.poll_options.build(activity: swim)
    other_poll.save!
    open_invite

    get new_guests_event_poll_response_path(@event, other_poll)

    assert_response :not_found
  end

  private

  def open_invite
    post guest_invitation_path(token: @participant.token)
  end
end
