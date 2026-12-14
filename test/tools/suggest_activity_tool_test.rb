require "test_helper"

class SuggestActivityToolTest < ActiveSupport::TestCase
  setup do
    @event = create_event
    @tool = SuggestActivityTool.new(@event)
  end

  def suggest(title:, category:)
    @tool.execute(title: title, description: "Fun", location: "Lisbon",
                  price: 10, reasoning: "Fits everyone", category: category)
  end

  test "a card keeps its category, and an unknown one becomes other" do
    assert_no_difference -> { Activity.count } do
      suggest(title: "Surf lesson", category: "Beach")
      suggest(title: "Moon walk", category: "spaceflight")
    end

    assert_equal %w[beach other], @tool.suggestions.pluck("category")
  end

  test "an activity already in the event shows its own category" do
    @event.activities.create!(title: "Bowling", category: "games")

    suggest(title: "bowling", category: "sports")

    card = @tool.suggestions.first
    assert_equal ["Bowling", "games", true], card.values_at("title", "category", "added")
  end
end
