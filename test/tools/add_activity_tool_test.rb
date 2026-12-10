require "test_helper"

class AddActivityToolTest < ActiveSupport::TestCase
  setup do
    @event = create_event
    @tool = AddActivityTool.new(@event)
  end

  def add(title: "Bowling")
    @tool.execute(title: title, description: "Ten-pin bowling", location: "City centre",
                  price: 12, reasoning: "Fits the budget")
  end

  test "adds an unpublished AI activity" do
    assert_difference -> { @event.activities.count }, 1 do
      assert add[:success]
    end

    activity = @event.activities.last
    assert activity.ai?
    assert_not activity.published?
  end

  test "refuses on a finalized event" do
    @event.update_columns(status: "finalized") # skip the final-plan validations

    assert_no_difference -> { Activity.count } do
      assert add[:error]
    end
  end

  test "refuses a duplicate title, ignoring case" do
    add(title: "Bowling")

    assert_no_difference -> { Activity.count } do
      assert add(title: "BOWLING")[:error]
    end
  end
end
