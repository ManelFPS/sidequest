require "test_helper"

class PollsControllerTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Date.new(2027, 1, 1)
    @event = create_event
    @bowling = @event.activities.create!(title: "Bowling")
    @karaoke = @event.activities.create!(title: "Karaoke")
    sign_in @event.organizer
  end

  test "the organizer creates an activity poll and a date poll in one submit" do
    get new_event_poll_path(@event)
    assert_response :success

    assert_difference -> { @event.polls.count } => 2, -> { PollOption.count } => 4 do
      post event_polls_path(@event), params: {
        activity_poll: { question: "Which activity?", activity_ids: [@bowling.id, @karaoke.id] },
        date_poll: { question: "When?", days: "2027-01-15, 2027-01-12",
                     times: { "2027-01-12" => "19:00", "2027-01-15" => "20:30" } }
      }
    end
    assert_redirected_to event_path(@event)

    date_poll = @event.polls.dates.sole
    assert_equal [Time.zone.local(2027, 1, 12, 19), Time.zone.local(2027, 1, 15, 20, 30)],
                 date_poll.poll_options.order(:starts_at).pluck(:starts_at)

    follow_redirect!
    assert_select "h3", "Which activity?"
    assert_select "h3", "When?"
  end

  test "a section left empty is skipped" do
    assert_difference -> { @event.polls.dates.count } => 1, -> { @event.polls.activities.count } => 0 do
      post event_polls_path(@event), params: {
        activity_poll: { question: "Which activity?" },
        date_poll: { question: "When?", days: "2027-01-12, 2027-01-15",
                     times: { "2027-01-12" => "19:00", "2027-01-15" => "19:00" } }
      }
    end

    assert_redirected_to event_path(@event)
  end

  test "if one poll is invalid, neither is saved" do
    assert_no_difference "Poll.count" do
      post event_polls_path(@event), params: {
        activity_poll: { question: "Which activity?", activity_ids: [@bowling.id, @karaoke.id] },
        date_poll: { question: "When?", days: "2027-01-15", times: { "2027-01-15" => "19:00" } }
      }
    end

    assert_response :unprocessable_entity
    assert_select "li", "Add at least two options"
    assert_select "input[name='activity_poll[activity_ids][]'][checked]", count: 2
  end

  test "a picked day without a time gets 19:00" do
    assert_difference "Poll.count", 1 do
      post event_polls_path(@event), params: {
        date_poll: { question: "When?", days: "2027-01-12, 2027-01-15",
                     times: { "2027-01-12" => "20:30", "2027-01-15" => "" } }
      }
    end

    assert_equal [Time.zone.local(2027, 1, 12, 20, 30), Time.zone.local(2027, 1, 15, 19)],
                 Poll.last.poll_options.order(:starts_at).pluck(:starts_at)
  end

  test "an impossible time is rejected, and the form keeps the days and times" do
    assert_no_difference "Poll.count" do
      post event_polls_path(@event), params: {
        date_poll: { question: "When?", days: "2027-01-12, 2027-01-15",
                     times: { "2027-01-12" => "19:00", "2027-01-15" => "25:99" } }
      }
    end

    assert_response :unprocessable_entity
    assert_select "li", "Pick a valid time for Fri 15 Jan"
    assert_select "input[name='date_poll[days]'][value=?]", "2027-01-12, 2027-01-15"
    assert_select "input[name='date_poll[times][2027-01-12]'][value='19:00']"
    assert_select "input[name='date_poll[times][2027-01-15]']"
  end

  test "submitting with nothing picked asks for options" do
    assert_no_difference "Poll.count" do
      post event_polls_path(@event), params: {
        activity_poll: { question: "Which activity?" }, date_poll: { question: "When?", days: "" }
      }
    end

    assert_response :unprocessable_entity
    assert_match "Pick at least two activities or two days.", response.body
  end

  test "the new poll page shows how many participants are free each day" do
    %w[Ana Ben].each do |name|
      @event.participants.create!(name: name).availabilities.create!(available_on: Date.new(2027, 1, 15))
    end

    get new_event_poll_path(@event)

    assert_select "li", text: /Fri 15 Jan\s+2 of 2 free/
  end

  test "the new poll page still loads when the planning window is over" do
    travel_to Date.new(2027, 2, 1)

    get new_event_poll_path(@event)

    assert_response :success
    assert_match "The planning window is over", response.body
  end

  test "another organizer can't add polls to the event" do
    sign_in create_organizer(email: "other@example.com")

    post event_polls_path(@event), params: {
      activity_poll: { question: "Which?", activity_ids: [@bowling.id, @karaoke.id] }
    }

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
