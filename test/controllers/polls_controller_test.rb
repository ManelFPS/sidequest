require "test_helper"

class PollsControllerTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Date.new(2027, 1, 1)
    @event = create_event
    @bowling = @event.activities.create!(title: "Bowling", published: true)
    @karaoke = @event.activities.create!(title: "Karaoke", published: true)
    sign_in @event.organizer
  end

  test "the organizer creates an activity poll and sees it on the event page" do
    get new_event_poll_path(@event, kind: "activities")
    assert_response :success

    assert_difference -> { @event.polls.count } => 1, -> { PollOption.count } => 2 do
      post event_polls_path(@event), params: { poll: {
        question: "Which activity?", kind: "activities", activity_ids: [@bowling.id, @karaoke.id]
      } }
    end
    assert_redirected_to event_path(@event)

    follow_redirect!
    assert_select "h3", "Which activity?"
  end

  test "the new date poll page shows how many participants are free each day" do
    %w[Ana Ben].each do |name|
      @event.participants.create!(name: name).availabilities.create!(available_on: Date.new(2027, 1, 15))
    end

    get new_event_poll_path(@event, kind: "dates")

    assert_select "li", text: /Fri 15 Jan\s+2 of 2 free/
  end

  test "a date poll with only one date is rejected" do
    assert_no_difference "Poll.count" do
      post event_polls_path(@event), params: { poll: {
        question: "When?", kind: "dates", starts_at: ["2027-01-15T19:00", "", "", ""]
      } }
    end

    assert_response :unprocessable_entity
    assert_select "li", "Add at least two options"
  end

  test "another organizer can't add polls to the event" do
    sign_in create_organizer(email: "other@example.com")

    post event_polls_path(@event), params: { poll: {
      question: "Which?", kind: "activities", activity_ids: [@bowling.id, @karaoke.id]
    } }

    assert_response :not_found
  end

  test "polls can't be added once the event is finalized" do
    @event.update!(status: :finalized, selected_activity: @bowling,
                   scheduled_at: Time.zone.local(2027, 1, 15, 19))

    get new_event_poll_path(@event)

    assert_redirected_to event_path(@event)
  end

  test "the organizer deletes a poll" do
    poll = @event.polls.build(question: "Which?", kind: :activities)
    poll.poll_options.build(activity: @bowling)
    poll.poll_options.build(activity: @karaoke)
    poll.save!

    assert_difference "Poll.count", -1 do
      delete event_poll_path(@event, poll)
    end
    assert_redirected_to event_path(@event)
  end
end
