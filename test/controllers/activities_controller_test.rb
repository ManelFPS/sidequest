require "test_helper"

class ActivitiesControllerTest < ActionDispatch::IntegrationTest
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
