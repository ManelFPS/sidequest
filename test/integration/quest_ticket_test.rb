require "test_helper"

# The final plan's ticket and its "Add to calendar" file.
class QuestTicketTest < ActionDispatch::IntegrationTest
  setup do
    @event = create_event
    @activity = @event.activities.create!(title: "Bowling; fun, loud", location: "Main St 1", description: "a\nb")
    @event.update!(status: :finalized, selected_activity: @activity,
                   scheduled_at: Time.zone.local(2027, 1, 15, 20))
    @sam = @event.participants.create!(name: "Sam")
  end

  test "a guest's invite link shows a ticket with their name" do
    travel_to Time.zone.local(2027, 1, 12, 10) do
      get guest_invitation_path(token: @sam.token)
    end

    assert_select ".quest-ticket__stub", text: /3\s+days to go\s+Ticket for\s+Sam\s+0 going/
    assert_select ".quest-ticket__stamp", 0
    assert_select "a[href^='https://www.google.com/maps']", text: "Open map"
  end

  test "the ticket is stamped once the guest is going" do
    @sam.update!(rsvp: :going)
    get guest_invitation_path(token: @sam.token)

    assert_select ".quest-ticket__stamp", text: "Going"
  end

  test "the countdown's words" do
    { [2027, 1, 14, 19] => "day to go", [2027, 1, 14, 21] => "Tomorrow", [2027, 1, 15, 9] => "Today",
      [2027, 1, 15, 21] => "Now", [2027, 1, 16, 9] => "Done" }.each do |now, words|
      travel_to Time.zone.local(*now) do
        get guest_invitation_path(token: @sam.token)
        assert_select ".quest-ticket__stub", text: /#{words}/
      end
    end
  end

  test "the calendar file works without an account and keeps the local time" do
    get guest_invitation_path(token: @sam.token)
    get css_select("a[href*='/calendar/']").first["href"]

    assert_response :success
    assert_equal "text/calendar", response.media_type
    assert_includes response.body, "DTSTART:20270115T200000\r\n"
    assert_includes response.body, "SUMMARY:Bowling\\; fun\\, loud (Weekend trip)\r\n"
    assert_includes response.body, "DESCRIPTION:a\\nb\r\n"
  end

  test "no calendar file for a plain id, an old link or a reopened event" do
    link = @event.signed_id(purpose: :calendar, expires_in: 1.day)
    get event_calendar_path(@event.id)
    assert_response :not_found

    travel(2.days) { get event_calendar_path(link) }
    assert_response :not_found

    @event.reopen!
    get event_calendar_path(link)
    assert_response :not_found
  end
end
