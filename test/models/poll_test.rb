require "test_helper"

class PollTest < ActiveSupport::TestCase
  test "results count points per option, best first, and none of the above separately" do
    event = create_event
    poll = event.polls.build(question: "Which activity?", kind: :activities)
    bowling, karaoke, hike = %w[Bowling Karaoke Hike].map do |title|
      poll.poll_options.build(activity: event.activities.create!(title: title, published: true))
    end
    poll.save!

    vote(poll, "Ana", bowling => 1, karaoke => 2)
    vote(poll, "Ben", karaoke => 1)
    poll.poll_responses.create!(participant: event.participants.create!(name: "Cy"), none_of_the_above: true)

    # 3 options: 1st = 3 points, 2nd = 2 points.
    results = poll.results
    assert_equal [karaoke, bowling, hike], results.map { |row| row[:option] }
    assert_equal [5, 3, 0], results.map { |row| row[:points] }
    assert_equal [1, 1, 0], results.map { |row| row[:first_choices] }
    assert_equal 1, poll.none_of_the_above_count
  end

  test "a new poll needs at least two options" do
    event = create_event
    poll = event.polls.build(question: "Which activity?", kind: :activities)
    poll.poll_options.build(activity: event.activities.create!(title: "Bowling", published: true))

    assert_not poll.save
    assert_includes poll.errors[:base], "Add at least two options"
  end

  private

  def vote(poll, name, ranks)
    participant = poll.event.participants.create!(name: name)
    poll.poll_responses.create!(
      participant: participant,
      poll_choices_attributes: ranks.map { |option, rank| { poll_option_id: option.id, rank: rank } }
    )
  end
end
