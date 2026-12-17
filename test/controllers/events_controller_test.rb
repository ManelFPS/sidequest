require "test_helper"

class EventsControllerTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Date.new(2027, 1, 1)
    @organizer = create_organizer
    @event = create_event(user: @organizer)
    @participant = @event.participants.create!(name: "Sam")
  end

  test "the open dashboard shows the planning steps, linking to their cards; a final plan doesn't" do
    sign_in @organizer

    get event_path(@event)

    assert_select "nav[aria-label='Planning steps'] a", 5
    %w[participants ideas polls make-it-final].each do |anchor|
      assert_select "nav[aria-label='Planning steps'] a[href='##{anchor}']"
      assert_select "section##{anchor}"
    end

    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))
    get event_path(@event)

    assert_select "nav[aria-label='Planning steps']", 0
  end

  test "the organizer sees the participants panel with invite links" do
    sign_in @organizer

    get event_path(@event)

    assert_response :success
    assert_select "h5", "Guests"
    assert_match "0 of 1 responded", response.body
    assert_match "Sam", response.body
    assert_select "input[value=?]", guest_invitation_url(token: @participant.token)
    assert_select "[data-controller=clipboard] button[data-action=?]", "clipboard#copy"
  end

  test "each participant row has Copy, and the other actions in its menu" do
    sign_in @organizer

    get event_path(@event)

    assert_select "li[data-controller=clipboard]", 1 do
      assert_select "button[data-action='clipboard#copy']", 1
      assert_select ".dropdown-menu" do
        assert_select "a[href=?]", edit_event_participant_path(@event, @participant), text: /Edit/
        assert_select "form[action=?] button", regenerate_access_event_participant_path(@event, @participant), text: /New link/
        assert_select "form[action=?] button", revoke_access_event_participant_path(@event, @participant), text: /Revoke link/
        assert_select "form[action=?] button", event_participant_path(@event, @participant), text: /Remove/
      end
    end
  end

  test "the organizer can send an invite link by WhatsApp or email" do
    @event.update_columns(name: "Fish & Chips")
    sign_in @organizer

    get event_path(@event)

    link = guest_invitation_url(token: @participant.token)
    message = "Hi Sam, you're invited to Fish & Chips! Share your dates and preferences here:"

    whatsapp = URI(css_select("[data-controller=clipboard] a[href^='https://wa.me/']").first["href"])
    assert_equal "#{message}\n#{link}", URI.decode_www_form(whatsapp.query).to_h["text"]

    email = css_select("[data-controller=clipboard] a[href^='mailto:']").first["href"]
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

    # The ticket shows the activity's icon tile ("other" = violet sparkles).
    assert_select ".quest-ticket .icon-tile--band.icon-tile--violet[title=Other]"
    assert_select ".icon-tile--md[title=Other]" # the header shows the chosen idea's icon
    assert_match "Going (1)", response.body
    assert_match "No reply yet (1)", response.body
    assert_select "span", text: "(free that day)", count: 1
    # The organizer didn't join in, so there's no "My reply" button.
    assert_select "form[action=?]", join_event_participants_path(@event), count: 0
  end

  test "the organizer undoes finalize, keeps the plan prefilled and can finalize again" do
    bowling = @event.activities.create!(title: "Bowling")
    @event.update!(status: :finalized, selected_activity: bowling, scheduled_at: Time.zone.local(2027, 1, 15, 19))
    @participant.update!(rsvp: :going)
    sign_in @organizer

    get event_path(@event)
    assert_select "form[action=?] button", reopen_event_path(@event), text: "Undo finalize"

    patch reopen_event_path(@event)
    assert_redirected_to event_path(@event)
    assert @event.reload.collecting?
    assert_nil @participant.reload.rsvp

    follow_redirect!
    assert_select "form[action=?] button", reopen_event_path(@event), count: 0
    assert_select "select[name='event[selected_activity_id]'] option[selected][value=?]", bowling.id.to_s
    assert_select "input[name='event[scheduled_at]'][value='2027-01-15T19:00']"

    patch finalize_event_path(@event), params: { event: {
      selected_activity_id: bowling.id, scheduled_at: "2027-01-16T20:00"
    } }
    assert @event.reload.finalized?
    assert_equal Time.zone.local(2027, 1, 16, 20), @event.scheduled_at
  end

  test "only the organizer can undo finalize, and only on a finalized event" do
    bowling = @event.activities.create!(title: "Bowling")

    sign_in @organizer
    patch reopen_event_path(@event)
    assert_equal "Only a finalized quest can be reopened.", flash[:alert]

    @event.update!(status: :finalized, selected_activity: bowling, scheduled_at: Time.zone.local(2027, 1, 15, 19))
    sign_in create_organizer(email: "other@example.com")
    patch reopen_event_path(@event)
    assert_response :not_found

    sign_out :user
    patch reopen_event_path(@event)
    assert_redirected_to new_user_session_path
    assert @event.reload.finalized?
  end

  test "the finalize date field can't go before now or past the planning window" do
    travel_to Time.zone.local(2027, 1, 12, 18, 30)
    @event.activities.create!(title: "Bowling")
    sign_in @organizer

    get event_path(@event)

    assert_select "input[name='event[scheduled_at]'][data-controller='datepicker']" \
                  "[data-datepicker-time-value='true']" \
                  "[data-datepicker-min-value='2027-01-12T18:30'][data-datepicker-max-value='2027-01-20T23:59']"
  end

  test "the dashboard has one New poll button" do
    sign_in @organizer

    get event_path(@event)

    assert_select "a[href=?]", new_event_poll_path(@event), text: "New poll", count: 1
  end

  test "the sidebar links to SideKick only once the chat exists" do
    sign_in @organizer

    get event_path(@event)
    assert_select "aside.sidebar a[href=?]", event_path(@event), text: /Overview/
    assert_select "aside.sidebar .sidebar-section-title", text: @event.name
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

  test "the phone top bar has a SideKick button: a POST until the chat exists, then a link" do
    sign_in @organizer

    get event_path(@event)
    assert_select "header.app-topbar form[action=?][method=post] button", event_ai_chat_path(@event),
                  text: /SideKick/

    AiChat.create!(event: @event)
    get event_path(@event)
    assert_select "header.app-topbar a[href=?]", event_ai_chat_path(@event), text: /SideKick/
    assert_select "header.app-topbar form", count: 0
  end

  test "no top bar SideKick button on a finalized event or on the SideKick page itself" do
    AiChat.create!(event: @event)
    sign_in @organizer

    get event_ai_chat_path(@event)
    assert_select "header.app-topbar a[href=?]", event_ai_chat_path(@event), count: 0

    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))
    get event_path(@event)
    assert_select "header.app-topbar a[href=?]", event_ai_chat_path(@event), count: 0
  end

  test "another organizer opening an invite link sees no links to the event's own pages" do
    AiChat.create!(event: @event)
    sign_in create_organizer(email: "other@example.com")

    get guest_invitation_path(token: @participant.token)

    assert_response :success
    assert_select "aside.sidebar a[href=?]", event_path(@event), count: 0
    assert_select "a[href=?]", event_ai_chat_path(@event), count: 0
    assert_select "header.app-topbar form[action=?]", event_ai_chat_path(@event), count: 0
  end

  test "the dashboard shows who we're waiting for, with a Nudge that holds a reminder and their link" do
    sign_in @organizer

    get event_path(@event)

    assert_select "#waiting-for li", count: 1, text: /Sam\s+dates & preferences/
    reminder = "Hi Sam, for Weekend trip: please add your dates & preferences. " \
               "Your personal link:\n#{guest_invitation_url(token: @participant.token)}"
    assert_select "#waiting-for a[href=?]", "https://wa.me/?text=#{ERB::Util.url_encode(reminder)}", text: /Nudge/
    assert_select "#waiting-for a[href^='mailto:?subject=Reminder%3A%20Weekend%20trip']"
  end

  test "once everyone has answered, the dashboard says so" do
    @participant.update!(submitted_at: Time.current)
    sign_in @organizer

    get event_path(@event)

    assert_select "#waiting-for", count: 0
    assert_select "#participants [data-fold-target=header]", text: /Everyone has answered and voted/
  end

  test "Make it final is prefilled with the best free day, and says why" do
    @event.activities.create!(title: "Bowling")
    @participant.update!(available_dates: "2027-01-14")
    sign_in @organizer

    get event_path(@event)

    assert_select "input[name='event[scheduled_at]'][value=?]", "2027-01-14T19:00"
    assert_select "#suggested-plan", text: /Thu 14 Jan, when 1 of 1 are free\. Pick a time\./
  end

  test "after Undo finalize, the suggestion beats the old choice" do
    bowling = @event.activities.create!(title: "Bowling")
    @participant.update!(available_dates: "2027-01-14")
    @event.update_columns(selected_activity_id: bowling.id, scheduled_at: Time.zone.local(2027, 1, 12, 20))
    sign_in @organizer

    get event_path(@event)

    assert_select "input[name='event[scheduled_at]'][value=?]", "2027-01-14T19:00"
    assert_select "select[name='event[selected_activity_id]'] option[selected][value=?]", bowling.id.to_s
    assert_select "#suggested-plan", text: /Thu 14 Jan/
  end

  test "what the organizer typed stays after a validation error" do
    bowling = @event.activities.create!(title: "Bowling")
    @participant.update!(available_dates: "2027-01-14")
    sign_in @organizer

    patch finalize_event_path(@event), params: { event: { selected_activity_id: bowling.id,
                                                          scheduled_at: "2027-02-20T20:00" } }

    assert_response :unprocessable_entity
    assert_select "input[name='event[scheduled_at]'][value=?]", "2027-02-20T20:00"
    assert_select "#suggested-plan", count: 0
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

  test "the edit page's Delete quest button sends a DELETE, from its own form" do
    sign_in @organizer
    get edit_event_path(@event)

    assert_select "form[action=?]:has(input[name=_method][value=delete])", event_path(@event) do
      assert_select "button", "Delete quest"
    end
    assert_select "form[data-confirm-button=Delete]" # the pop-up's button says Delete, not Remove
  end

  test "the open dashboard counts guests only, the same in the step strip and the Guests card" do
    sign_in @organizer
    @event.participants.create!(name: "Organizer", user: @organizer, submitted_at: Time.current) # joined in

    get event_path(@event)

    assert_select "nav[aria-label='Planning steps']", text: /1 guest/
    assert_select "nav[aria-label='Planning steps']", text: /0 of 1/
    assert_match "0 of 1 responded", response.body
    assert_select ".badge", "Planning" # not our internal status name, "Collecting"
  end

  test "another organizer cannot see the event" do
    sign_in create_organizer(email: "other@example.com")

    get event_path(@event)

    assert_response :not_found
  end

  test "the open dashboard folds the long parts: ideas as compact rows, the guest list, older polls, the finalize form" do
    ideas = 5.times.map { |i| @event.activities.create!(title: "Idea #{i}", created_at: i.hours.ago) }
    old_poll, new_poll = 2.times.map do |i|
      poll = @event.polls.build(question: "Poll #{i}", kind: :activities, created_at: (2 - i).hours.ago)
      ideas.first(2).each { |idea| poll.poll_options.build(activity: idea) }
      poll.tap(&:save!)
    end
    sign_in @organizer

    get event_path(@event)

    # Ideas: more than 4, so the card starts folded; each idea has its card and a compact row.
    assert_select "section#ideas.ideas-card[data-controller=fold][data-fold-open=false]" do
      assert_select "button.fold-arrow[aria-expanded=false][aria-controls=activities]"
      assert_select "#column_activity_#{ideas.last.id} .idea-compact", text: /Idea 4/
      assert_select "#column_activity_#{ideas.last.id} .idea-full"
    end
    # Guests exist, so the list and add form fold; the summary line stays in the header.
    assert_select "section#participants[data-fold-open=false]" do
      assert_select "[data-fold-target=header]", text: /0 of 1 responded/
      assert_select "#participants-body[hidden] input[name='participant[name]']"
    end
    # Polls: newest on top; one arrow for all of them; the newest poll's results open, older ones folded.
    assert_select "#polls-list [data-controller=fold]:first-child#poll-#{new_poll.id}"
    assert_select "section#polls[data-controller=fold-group] button.fold-arrow[data-action='fold-group#toggle']"
    assert_select "#poll-#{new_poll.id}[data-fold-open=true] #poll-#{new_poll.id}-body:not([hidden])"
    assert_select "#poll-#{old_poll.id}[data-fold-open=false] #poll-#{old_poll.id}-body[hidden]"
    # Header: still planning, so the violet calendar tile.
    assert_select ".icon-tile--md.icon-tile--violet[title=?]", "Still planning"
    # Make it final: folded, and opening it doesn't scroll the column (SideKick stays in view).
    assert_select "section#make-it-final[data-controller=fold]:not([data-fold-scroll-value]) #make-it-final-body[hidden]"
  end

  test "with few ideas and no guests yet, the ideas and participants cards start open" do
    @participant.destroy!
    @event.activities.create!(title: "Bowling")
    sign_in @organizer

    get event_path(@event)

    assert_select "section#ideas[data-fold-open=true]"
    assert_select "section#participants[data-fold-open=true] #participants-body:not([hidden])"
  end

  test "when finalizing fails, the Make it final form comes back open" do
    bowling = @event.activities.create!(title: "Bowling")
    sign_in @organizer

    patch finalize_event_path(@event), params: { event: { selected_activity_id: bowling.id,
                                                          scheduled_at: "2027-02-20T20:00" } }

    assert_response :unprocessable_entity
    assert_select "section#make-it-final[data-fold-forced-value=true] #make-it-final-body:not([hidden])"
  end

  test "on a final plan, invite links and poll results are folded away with their counts" do
    bowling = @event.activities.create!(title: "Bowling")
    poll = @event.polls.build(question: "Which activity?", kind: :activities)
    poll.poll_options.build(activity: bowling)
    poll.poll_options.build(activity: @event.activities.create!(title: "Karaoke"))
    poll.save!
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: bowling.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))
    sign_in @organizer

    get event_path(@event)

    assert_select "h5", "Who's coming" # always open
    { "invite-links" => ["Invite links", "1"], "poll-results" => ["Poll results", "1"] }.each do |prefix, (title, count)|
      fold_id = "#{prefix}-#{@event.id}"
      assert_select "section##{fold_id}[data-controller=fold][data-fold-open=false]" do
        assert_select "[data-fold-target=header] h5", text: /#{title}\s+#{count}/
        assert_select "button.fold-arrow[aria-expanded=false][aria-controls=?]", "#{fold_id}-body"
        assert_select "##{fold_id}-body[hidden]"
      end
    end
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

  test "success messages close after 4 seconds, warnings after 8" do
    sign_in @organizer

    patch event_path(@event), params: { event: { name: "Renamed" } }
    follow_redirect!
    assert_select ".alert[data-controller=auto-dismiss]", text: /Quest updated/

    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))
    get edit_event_path(@event)
    follow_redirect!
    assert_select ".alert-warning[data-controller=auto-dismiss][data-auto-dismiss-delay-value='8000']",
                  text: /already been finalized/
  end
end
