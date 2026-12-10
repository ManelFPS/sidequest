require "test_helper"

class ActivitiesControllerTest < ActionDispatch::IntegrationTest
  test "the organizer adds an activity, which starts unpublished" do
    event = create_event
    sign_in event.organizer

    get new_event_activity_path(event)
    assert_response :success

    assert_difference -> { event.activities.count }, 1 do
      post event_activities_path(event), params: { activity: { title: "Karaoke", price: "0" } }
    end

    assert_redirected_to event_path(event)
    karaoke = event.activities.find_by!(title: "Karaoke")
    refute karaoke.published?
    assert karaoke.manual?
  end
  test "an activity that's in a poll can't be unpublished" do
    event = create_event
    bowling = event.activities.create!(title: "Bowling", published: true)
    karaoke = event.activities.create!(title: "Karaoke", published: true)
    poll = event.polls.build(question: "Which?", kind: :activities)
    poll.poll_options.build(activity: bowling)
    poll.poll_options.build(activity: karaoke)
    poll.save!
    sign_in event.organizer

    patch unpublish_event_activity_path(event, bowling)

    assert_redirected_to event_path(event)
    assert bowling.reload.published?
  end
end
