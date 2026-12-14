require "test_helper"

class EventsControllerTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Date.new(2027, 1, 1)
    @organizer = create_organizer
    @event = create_event(user: @organizer)
    @participant = @event.participants.create!(name: "Sam")
  end

  test "the organizer sees the participants panel with invite links" do
    sign_in @organizer

    get event_path(@event)

    assert_response :success
    assert_select "h5", "Participants"
    assert_match "0 of 1 responded", response.body
    assert_match "Sam", response.body
    assert_select "input[value=?]", guest_invitation_url(token: @participant.token)
    assert_select "[data-controller=clipboard] button[data-action=?]", "clipboard#copy"
  end

  test "the organizer can send an invite link by WhatsApp or email" do
    @event.update_columns(name: "Fish & Chips")
    sign_in @organizer

    get event_path(@event)

    link = guest_invitation_url(token: @participant.token)
    message = "Hi Sam, you're invited to Fish & Chips! Share your dates and preferences here:"

    whatsapp = URI(css_select("a[href^='https://wa.me/']").first["href"])
    assert_equal "#{message}\n#{link}", URI.decode_www_form(whatsapp.query).to_h["text"]

    email = css_select("a[href^='mailto:']").first["href"]
    fields = URI.decode_www_form(email.delete_prefix("mailto:?")).to_h
    assert_equal "Invitation: Fish & Chips", fields["subject"]
    assert_equal "#{message}\r\n#{link}", fields["body"]
  end

  test "the dashboard shows SideKick and the best days in the planning window" do
    @participant.availabilities.create!(available_on: Date.new(2027, 1, 12))
    sign_in @organizer

    get event_path(@event)

    # No chat yet, so "Ask SideKick" must POST (a GET must not create the chat).
    assert_select "form[action=?][method=post]", event_ai_chat_path(@event)
    assert_select "h5", "Planning window"
    assert_match "1 of 1 free", response.body
  end

  test "date poll results show only the ranking, not how many are free" do
    @participant.availabilities.create!(available_on: Date.new(2027, 1, 12))
    poll = @event.polls.build(question: "Which day?", kind: :dates)
    poll.poll_options.build(starts_at: Time.zone.local(2027, 1, 12, 19))
    poll.poll_options.build(starts_at: Time.zone.local(2027, 1, 15, 19))
    poll.save!
    sign_in @organizer

    get event_path(@event)

    # The planning window card still shows "1 of 1 free"; the poll results don't.
    assert_select "span.fw-medium", text: "Tue 12 Jan 2027, 19:00"
    assert_select "span.fw-medium", text: /free/, count: 0
  end

  test "who's coming shows replies, and a hint for people who haven't replied but are free" do
    @participant.availabilities.create!(available_on: Date.new(2027, 1, 15))
    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))
    @event.participants.create!(name: "Ana").update!(rsvp: :going)
    sign_in @organizer

    get event_path(@event)

    assert_match "Going (1)", response.body
    assert_match "No reply yet (1)", response.body
    assert_select "span", text: "(free that day)", count: 1
    # The organizer didn't join in, so there's no "My reply" button.
    assert_select "form[action=?]", join_event_participants_path(@event), count: 0
  end

  test "the dashboard has one New poll button" do
    sign_in @organizer

    get event_path(@event)

    assert_select "a[href=?]", new_event_poll_path(@event), text: "New poll", count: 1
  end

  test "the sidebar links to SideKick only once the chat exists" do
    sign_in @organizer

    get event_path(@event)
    assert_select "aside.sidebar a[href=?]", event_ai_chat_path(@event), count: 0

    AiChat.create!(event: @event)
    get event_path(@event)
    assert_select "aside.sidebar a[href=?]", event_ai_chat_path(@event), count: 1
  end

  test "the sidebar hides SideKick on a finalized event" do
    AiChat.create!(event: @event)
    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))
    sign_in @organizer

    get event_path(@event)

    assert_select "aside.sidebar a[href=?]", event_ai_chat_path(@event), count: 0
  end

  test "the organizer creates an event from the new event page" do
    sign_in @organizer
    group = @event.group

    get new_group_event_path(group)
    assert_response :success
    assert_select "h5", "What happens next"

    assert_difference -> { group.events.count }, 1 do
      post group_events_path(group), params: { event: {
        name: "New Year dinner", earliest_date: "2027-01-10", latest_date: "2027-01-12"
      } }
    end
    assert_redirected_to event_path(group.events.find_by!(name: "New Year dinner"))
  end

  test "the edit page uses our datepicker for the planning window" do
    sign_in @organizer

    get edit_event_path(@event)
    assert_response :success
    assert_select "input[name='event[earliest_date]'][data-controller=datepicker][value=?]",
                  @event.earliest_date.iso8601
    assert_select "input[name='event[latest_date]'][data-controller=datepicker][value=?]",
                  @event.latest_date.iso8601
  end

  test "another organizer cannot see the event" do
    sign_in create_organizer(email: "other@example.com")

    get event_path(@event)

    assert_response :not_found
  end

  test "a finalized event shows the plan instead of the participants panel" do
    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))
    sign_in @organizer

    get event_path(@event)

    assert_response :success
    assert_match "IT'S A PLAN", response.body
    assert_match "Friday, 15 January 2027", response.body
    assert_match "19:00", response.body
    assert_match "Price unknown", response.body
    assert_select "h5", text: "Polls", count: 0 # no polls, voting closed: no empty panel
    assert_select "h5", text: "Participants", count: 0
    assert_select "h5", "Who's coming"
    assert_match "No reply yet (1)", response.body
    assert_select "input[value=?]", guest_invitation_url(token: @participant.token)
    assert_select "[data-controller=clipboard] button[data-action=?]", "clipboard#copy"
    assert_select "form[action=?]", regenerate_access_event_participant_path(@event, @participant)
  end

  test "the organizer deletes a finalized event and everything in it" do
    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))
    sign_in @organizer

    get event_path(@event)
    assert_select "form[action=?] input[name=_method][value=delete]", event_path(@event)

    assert_difference -> { Event.count } => -1, -> { Participant.count } => -1, -> { Activity.count } => -1 do
      delete event_path(@event)
    end
    assert_redirected_to group_path(@event.group)
  end

  test "another organizer cannot delete the event" do
    sign_in create_organizer(email: "other@example.com")

    assert_no_difference -> { Event.count } do
      delete event_path(@event)
    end
    assert_response :not_found
  end

  test "success messages close by themselves, warnings stay" do
    sign_in @organizer

    patch event_path(@event), params: { event: { name: "Renamed" } }
    follow_redirect!
    assert_select ".alert[data-controller=auto-dismiss]", text: /Event updated successfully/

    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))
    get edit_event_path(@event)
    follow_redirect!
    assert_select ".alert", text: /already been finalized/
    assert_select ".alert[data-controller=auto-dismiss]", count: 0
  end
end
