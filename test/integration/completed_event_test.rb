require "test_helper"

# After the plan's day: "Completed", and anonymous "How was it?" ratings.
class CompletedEventTest < ActionDispatch::IntegrationTest
  setup do
    @organizer = create_organizer
    @event = create_event(user: @organizer)
    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 20))
    @sam = @event.participants.create!(name: "Sam")
    travel_to Time.zone.local(2027, 1, 16, 10)
  end

  test "the dashboard shows Completed and anonymous ratings, without Undo finalize" do
    @event.update_columns(status: Event.statuses[:completed])
    @sam.update!(rating: 4, rating_comment: "Great night")
    @event.update_columns(status: Event.statuses[:finalized]) # completed again by opening the page
    sign_in @organizer

    get event_path(@event)

    assert @event.reload.completed?
    assert_select ".badge", text: "Completed"
    assert_select "#ratings", text: /4\.0\s+· 1 rating/
    assert_select "#ratings blockquote", text: "Great night"
    assert_select "#ratings", text: /Sam/, count: 0
    assert_select "form[action=?]", reopen_event_path(@event), count: 0
  end

  test "an organizer who joined in can rate it too" do
    @event.participants.create!(name: "Me", user: @organizer)
    sign_in @organizer

    get event_path(@event)
    assert_select "button", text: "My rating: how was it?"

    post join_event_participants_path(@event)
    follow_redirect!
    assert_select "h5", text: "How was it?"
  end

  test "the group page completes past events too" do
    sign_in @organizer

    get group_path(@event.group)

    assert_select ".badge", text: "Completed"
  end

  test "a guest rates the event, then changes their rating" do
    post guest_invitation_path(token: @sam.token)
    follow_redirect!
    assert_select "h5", text: "How was it?"

    patch rate_guests_event_participant_path(@event), params: { participant: { rating: 3 } }
    assert_equal 3, @sam.reload.rating

    patch rate_guests_event_participant_path(@event),
          params: { participant: { rating: 5, rating_comment: "Better than I said" } }
    assert_equal [5, "Better than I said"], [@sam.reload.rating, @sam.rating_comment]
  end

  test "the invite link of a completed event asks how it was" do
    get guest_invitation_path(token: @sam.token)

    assert_select "p", text: /this happened on Fri 15 Jan\. How was it\?/
    assert_select "button", text: "Rate it"
  end

  test "no rating before the event happened; no RSVP or undo once it's completed" do
    travel_to Time.zone.local(2027, 1, 15, 12) do
      post guest_invitation_path(token: @sam.token)
      patch rate_guests_event_participant_path(@event), params: { participant: { rating: 5 } }
      assert_nil @sam.reload.rating
    end

    post guest_invitation_path(token: @sam.token)
    patch rsvp_guests_event_participant_path(@event), params: { rsvp: "going" }
    assert_nil @sam.reload.rsvp

    sign_in @organizer
    patch reopen_event_path(@event)
    assert @event.reload.completed?
  end
end
