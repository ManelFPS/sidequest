require "test_helper"

class PollResponseTest < ActiveSupport::TestCase
  setup do
    @event = create_event
    @bowling = @event.activities.create!(title: "Bowling", published: true)
    @karaoke = @event.activities.create!(title: "Karaoke", published: true)
    @poll = @event.polls.build(question: "Which activity?", kind: :activities)
    @bowling_option = @poll.poll_options.build(activity: @bowling)
    @karaoke_option = @poll.poll_options.build(activity: @karaoke)
    @poll.save!
    @ana = @event.participants.create!(name: "Ana")
  end

  test "a ranked ballot saves with its choices in order" do
    response = ballot({ @karaoke_option => 1, @bowling_option => 2 })

    assert response.save
    assert_equal [@karaoke_option, @bowling_option], response.poll_choices.map(&:poll_option)
  end

  test "options left unranked in the form are ignored" do
    response = ballot({ @bowling_option => 1, @karaoke_option => "" })

    assert response.save
    assert_equal 1, response.poll_choices.count
  end

  test "a ballot needs at least one choice or none of the above, not both" do
    assert_not ballot({}).valid?
    assert ballot({}, none_of_the_above: true).valid?
    assert_not ballot({ @bowling_option => 1 }, none_of_the_above: true).valid?
  end

  test "ranks must go 1, 2, 3 without gaps or repeats" do
    assert_not ballot({ @bowling_option => 1, @karaoke_option => 3 }).valid?
    assert_not ballot({ @bowling_option => 1, @karaoke_option => 1 }).valid?
  end

  test "options from another poll are rejected" do
    other_poll = @event.polls.build(question: "Second round?", kind: :activities)
    foreign_option = other_poll.poll_options.build(activity: @bowling)
    other_poll.poll_options.build(activity: @karaoke)
    other_poll.save!

    assert_not ballot({ foreign_option => 1 }).valid?
  end

  test "participants from another event or with revoked access can't vote" do
    other_event = create_event(user: create_organizer(email: "other@example.com"))
    outsider = other_event.participants.create!(name: "Zed")
    revoked = @event.participants.create!(name: "Eve", access_revoked_at: Time.current)

    assert_not ballot({ @bowling_option => 1 }, participant: outsider).valid?
    assert_not ballot({ @bowling_option => 1 }, participant: revoked).valid?
  end

  test "voting is closed once the event is finalized" do
    @event.update!(status: :finalized, selected_activity: @bowling,
                   scheduled_at: Time.zone.local(2027, 1, 15, 19))

    response = ballot({ @bowling_option => 1 })

    assert_not response.valid?
    assert_includes response.errors[:base], "Voting is closed for this event"
  end

  test "a participant has only one ballot per poll" do
    ballot({ @bowling_option => 1 }).save!

    assert_not ballot({ @karaoke_option => 1 }).valid?
  end

  test "a participant can swap the order of their choices" do
    response = ballot({ @bowling_option => 1, @karaoke_option => 2 })
    response.save!
    first, second = response.poll_choices.to_a

    assert response.update(poll_choices_attributes: [
      { id: first.id, rank: 2 },
      { id: second.id, rank: 1 }
    ])
    assert_equal [@karaoke_option, @bowling_option], response.reload.poll_choices.map(&:poll_option)
  end

  private

  # Builds a ballot the way the voting form will send it: { option => rank }.
  def ballot(ranks, participant: @ana, none_of_the_above: false)
    @poll.poll_responses.build(
      participant: participant,
      none_of_the_above: none_of_the_above,
      poll_choices_attributes: ranks.map { |option, rank| { poll_option_id: option.id, rank: rank } }
    )
  end
end
