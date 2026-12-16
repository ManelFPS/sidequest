require "test_helper"

class AddActivityToolTest < ActiveSupport::TestCase
  setup do
    @event = create_event
    @tool = AddActivityTool.new(@event)
  end

  def add(title: "Bowling", category: "games")
    @tool.execute(title: title, description: "Ten-pin bowling", location: "City centre",
                  price: 12, reasoning: "Fits the budget", category: category)
  end

  test "adds an AI activity" do
    assert_difference -> { @event.activities.count }, 1 do
      assert add[:success]
    end

    assert @event.activities.last.ai?
    assert_equal "games", @event.activities.last.category
  end

  test "an unknown category becomes other" do
    add(category: "Spaceflight")

    assert_equal "other", @event.activities.last.category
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

  test "refuses an activity above the lowest budget, and allows anything without budgets" do
    @event.participants.create!(name: "Sam", budget: 10)
    @event.participants.create!(name: "Ana", budget: 30)

    assert_no_difference -> { Activity.count } do
      assert_match(/costs €12 per person, which is above the group's minimum budget of €10/, add[:error])
    end

    @event.participants.update_all(budget: nil)
    assert add[:success]
  end
end
