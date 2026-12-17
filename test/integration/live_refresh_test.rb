require "test_helper"
require "turbo/broadcastable/test_helper"

# Live refresh (Event#live_stream): the organizer's dashboard and the guests' quest page reload
# themselves when someone else changes the quest. The stream only says "refresh", never data.
class LiveRefreshTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  setup do
    travel_to Date.new(2027, 1, 1)
    @organizer = create_organizer
    @event = create_event(user: @organizer)
    @bowling = @event.activities.create!(title: "Bowling")
    @karaoke = @event.activities.create!(title: "Karaoke")
    @participant = @event.participants.create!(name: "Sam")
    @live = Turbo::StreamsChannel.signed_stream_name(@event.live_stream)
  end

  test "the dashboard and the guest page listen; the SideKick chat page doesn't" do
    sign_in @organizer
    get event_path(@event)
    assert_select "turbo-cable-stream-source[signed-stream-name=?]", @live

    AiChat.create!(event: @event)
    get event_ai_chat_path(@event)
    assert_select "turbo-cable-stream-source[signed-stream-name=?]", @live, count: 0
    sign_out @organizer

    post guest_invitation_path(token: @participant.token)
    get guests_event_participant_path(@event)
    assert_select "turbo-cable-stream-source[signed-stream-name=?]", @live
  end

  test "a guest's answers and votes refresh the pages" do
    post guest_invitation_path(token: @participant.token)

    refreshes = refreshes_for do
      patch guests_event_participant_path(@event), params: { participant: {
        name: "Sam", budget: 80, available_dates: "2027-01-11, 2027-01-15"
      } }
    end
    assert_equal ["refresh"], refreshes.map { |broadcast| broadcast["action"] }.uniq

    poll = @event.polls.build(question: "Which idea?", kind: :activities)
    options = [@bowling, @karaoke].map { |activity| poll.poll_options.build(activity: activity) }
    poll.save!

    refreshes = refreshes_for do
      post guests_event_poll_response_path(@event, poll), params: { poll_response: {
        none_of_the_above: "0",
        poll_choices_attributes: { "0" => { poll_option_id: options.first.id, rank: "1" } }
      } }
    end
    assert_not_empty refreshes, "a vote should refresh the dashboard"

    # Changing a vote only changes the ranked choices inside the ballot.
    choice = poll.response_for(@participant).poll_choices.sole
    refreshes = refreshes_for do
      patch guests_event_poll_response_path(@event, poll), params: { poll_response: {
        none_of_the_above: "0",
        poll_choices_attributes: { "0" => { id: choice.id, poll_option_id: options.first.id, rank: "" },
                                   "1" => { poll_option_id: options.last.id, rank: "1" } }
      } }
    end
    assert_equal [options.last], poll.response_for(@participant).poll_choices.map(&:poll_option)
    assert_not_empty refreshes, "a changed vote should refresh the dashboard"
  end

  test "the organizer's new poll and finalizing refresh the pages" do
    sign_in @organizer

    refreshes = refreshes_for do
      post event_polls_path(@event), params: {
        activity_poll: { question: "Which idea?", activity_ids: [@bowling.id, @karaoke.id] }
      }
    end
    assert_not_empty refreshes, "a new poll should refresh the guests' page"

    refreshes = refreshes_for do
      @event.update!(status: :finalized, selected_activity: @bowling, scheduled_at: Time.zone.local(2027, 1, 15, 19))
    end
    assert_not_empty refreshes, "finalizing should refresh the guests' page"
  end

  private

  # Refreshes go out through a background job (merged with others close by); run it to see them.
  def refreshes_for(&block)
    capture_turbo_stream_broadcasts(@event.live_stream) do
      perform_enqueued_jobs(only: Turbo::Streams::BroadcastStreamJob, &block)
    end
  end
end
