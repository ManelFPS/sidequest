require "test_helper"

class Guests::ActivitiesControllerTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Date.new(2027, 1, 1)
    @event = create_event
    @sam = @event.participants.create!(name: "Sam")
  end

  test "a guest suggests an idea, which the organizer sees as theirs" do
    @event.activities.create!(title: "Bowling")
    post guest_invitation_path(token: @sam.token)

    get guests_event_participant_path(@event)
    assert_select "#suggest-idea li", text: /Bowling/

    assert_difference -> { @event.activities.count }, 1 do
      post guests_event_activities_path(@event),
           params: { activity: { title: "Karaoke", location: "Lisbon", price: "8", category: "music" } }
    end

    karaoke = @event.activities.find_by!(title: "Karaoke")
    assert karaoke.guest?
    assert_equal [@sam, "music"], [karaoke.suggested_by, karaoke.category]
    follow_redirect!
    assert_select ".alert", text: /Karaoke was added/
    assert_select "#suggest-idea li", text: /Karaoke.*\(yours\)/m

    sign_in @event.organizer
    get event_path(@event)
    assert_select ".badge", text: "Suggested by Sam"
  end

  test "without a guest session there is no suggesting" do
    post guests_event_activities_path(@event), params: { activity: { title: "Karaoke" } }

    assert_redirected_to root_path
    assert_empty @event.activities
  end

  test "no new ideas once the plan is final, and the form is gone" do
    bowling = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: bowling.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 20))
    post guest_invitation_path(token: @sam.token)

    post guests_event_activities_path(@event), params: { activity: { title: "Karaoke" } }

    assert_not @event.activities.exists?(title: "Karaoke")
    follow_redirect!
    assert_select "#suggest-idea", count: 0
  end
end
