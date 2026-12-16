require "test_helper"

class RemoveActivityToolTest < ActiveSupport::TestCase
  setup do
    @event = create_event
    @bowling = @event.activities.create!(title: "Bowling")
  end

  def remove(title: "bowling", **options)
    RemoveActivityTool.new(@event, **options).execute(title: title)
  end

  test "the first request removes nothing and asks for a confirmation, mentioning lost poll votes" do
    poll = @event.polls.build(question: "Which activity?", kind: :activities)
    option = poll.poll_options.build(activity: @bowling)
    poll.poll_options.build(activity: @event.activities.create!(title: "Karaoke"))
    poll.save!
    poll.poll_responses.create!(participant: @event.participants.create!(name: "Sam"),
                                poll_choices_attributes: [{ poll_option_id: option.id, rank: 1 }])

    assert_no_difference -> { Activity.count } do
      result = remove
      assert result[:confirmation_needed]
      assert_includes result[:message], "'Bowling' and its 1 poll vote"
    end
  end

  test "removes it after a yes to a reply that named it" do
    assert_difference -> { Activity.count }, -1 do
      assert remove(confirmed: true, previous_reply: "Shall I remove Bowling? Reply yes.")[:success]
    end
  end

  test "a yes doesn't remove an activity SideKick didn't name" do
    assert_no_difference -> { Activity.count } do
      assert remove(confirmed: true, previous_reply: "Shall I remove Karaoke? Reply yes.")[:confirmation_needed]
    end
  end

  test "refuses once the plan is final" do
    @event.update_columns(status: "finalized") # skip the final-plan validations

    assert_no_difference -> { Activity.count } do
      assert remove(confirmed: true, previous_reply: "Remove Bowling?")[:error]
    end
  end
end
