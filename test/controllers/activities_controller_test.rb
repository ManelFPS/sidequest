require "test_helper"

class ActivitiesControllerTest < ActionDispatch::IntegrationTest
  test "the organizer adds an activity" do
    event = create_event
    sign_in event.organizer

    get new_event_activity_path(event)
    assert_response :success
    # "Kind of activity" is a grid of icon tiles (radio buttons), "other" chosen by default.
    assert_select ".category-picker input[type=radio][name='activity[category]']", Activity::CATEGORIES.size
    assert_select "input#activity_category_other[checked]"
    assert_select "label[for=activity_category_music] .icon-tile--violet + .category-picker__name", "Music & concerts"

    assert_difference -> { event.activities.count }, 1 do
      post event_activities_path(event), params: { activity: { title: "Karaoke", price: "0", category: "music" } }
    end

    assert_redirected_to event_path(event)
    karaoke = event.activities.find_by!(title: "Karaoke")
    assert karaoke.manual?
    assert_equal "music", karaoke.category

    follow_redirect!
    assert_select ".icon-tile.icon-tile--violet[title=?]", "Music & concerts"
  end

  # No publish step: a new idea can go straight into a poll and become the plan.
  test "a new activity can be polled and chosen as the final plan right away" do
    travel_to Date.new(2027, 1, 1)
    event = create_event
    sign_in event.organizer
    post event_activities_path(event), params: { activity: { title: "Bowling" } }
    post event_activities_path(event), params: { activity: { title: "Karaoke" } }
    bowling, karaoke = event.activities.order(:title).to_a

    assert_difference -> { event.polls.count }, 1 do
      post event_polls_path(event), params: { activity_poll: {
        question: "Which activity?", activity_ids: [bowling.id, karaoke.id]
      } }
    end

    patch finalize_event_path(event), params: { event: {
      selected_activity_id: bowling.id, scheduled_at: "2027-01-15T19:00"
    } }

    assert_redirected_to event_path(event)
    assert event.reload.finalized?
    assert_equal bowling, event.selected_activity
  end

  test "after undoing finalize, the kept plan activity can still be deleted" do
    travel_to Date.new(2027, 1, 1)
    event = create_event
    bowling = event.activities.create!(title: "Bowling")
    event.update!(status: :finalized, selected_activity: bowling, scheduled_at: Time.zone.local(2027, 1, 15, 19))
    event.reopen!
    sign_in event.organizer

    assert_difference -> { event.activities.count }, -1 do
      delete event_activity_path(event, bowling)
    end
    assert_nil event.reload.selected_activity_id
  end

  test "a booking link shows on the idea card and as Book on the final plan, also for guests" do
    event = create_event
    sign_in event.organizer

    post event_activities_path(event), params: { activity: { title: "Bowling", booking_url: "bowling.pt/book" } }
    follow_redirect!
    assert_select "a[href='https://bowling.pt/book'][rel~=noreferrer]", text: "Book ↗"

    bowling = event.activities.find_by!(title: "Bowling")
    event.update_columns(status: Event.statuses[:finalized], selected_activity_id: bowling.id,
                         scheduled_at: Time.zone.local(2027, 1, 15, 20))
    get event_path(event)
    assert_select "a.btn[href='https://bowling.pt/book']", text: "Book"

    sam = event.participants.create!(name: "Sam")
    get guest_invitation_path(token: sam.token)
    assert_select "a.btn[href='https://bowling.pt/book']", text: "Book"

    bowling.update_columns(booking_url: nil)
    get event_path(event)
    assert_select "a.btn", text: "Book", count: 0
  end

  test "removing an activity from the SideKick chat stays in the chat and refreshes its card" do
    event = create_event
    bowling = event.activities.create!(title: "Bowling")
    sign_in event.organizer

    assert_difference -> { event.activities.count }, -1 do
      delete event_activity_path(event, bowling), params: { from: "chat" }, as: :turbo_stream
    end

    assert_response :success
    assert_select "turbo-stream[action=replace][target=sidekick_activities]"
  end

  test "a failed removal from the SideKick chat goes back to the chat with a warning" do
    event = create_event
    bowling = event.activities.create!(title: "Bowling")
    sign_in event.organizer

    # The delete "fails": the transaction is skipped and returns nil.
    Activity.stub(:transaction, ->(*) {}) do
      delete event_activity_path(event, bowling), params: { from: "chat" }, as: :turbo_stream
    end

    assert_redirected_to event_ai_chat_path(event)
    assert_equal "The activity could not be deleted.", flash[:alert]
    assert event.activities.exists?(bowling.id)
  end
end
