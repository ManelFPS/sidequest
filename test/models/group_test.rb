require "test_helper"

class GroupTest < ActiveSupport::TestCase
  test "group must have a name" do
    # There is no users fixture: create_organizer comes from test/support/participant_test_data.rb
    group = Group.new(user: create_organizer, name: nil)

    assert_not group.valid?
    assert_includes group.errors[:name], "can't be blank"
  end

  test "deleting a group deletes its events and everything in them" do
    event = create_finalized_event_with_everything

    event.group.destroy!

    assert_everything_deleted
  end

  test "deleting a user deletes their groups and events" do
    event = create_finalized_event_with_everything

    event.organizer.destroy!

    assert_everything_deleted
    assert_equal 0, Group.count
  end

  private

  # Participant with availability and a vote, published activities in a poll,
  # an AI chat, and a final plan pointing at one of the activities.
  def create_finalized_event_with_everything
    event = create_event
    participant = event.participants.create!(name: "Ana")
    participant.availabilities.create!(available_on: Date.new(2027, 1, 12))

    poll = event.polls.build(question: "Which activity?", kind: :activities)
    options = %w[Bowling Karaoke].map do |title|
      poll.poll_options.build(activity: event.activities.create!(title: title, published: true))
    end
    poll.save!
    poll.poll_responses.create!(participant: participant,
                                poll_choices_attributes: [{ poll_option_id: options.first.id, rank: 1 }])

    event.create_ai_chat!.ai_messages.create!(role: "user", content: "Ideas?")

    # Votes are locked once finalized, so finalize last (skipping the final-plan validations).
    event.update_columns(status: Event.statuses[:finalized], selected_activity_id: options.first.activity_id,
                         scheduled_at: Time.zone.local(2027, 1, 15, 19))
    event
  end

  def assert_everything_deleted
    [Event, Participant, Availability, Activity, Poll, PollOption, PollResponse, PollChoice,
     AiChat, AiMessage].each do |model|
      assert_equal 0, model.count, "#{model.name} records left over"
    end
  end
end
