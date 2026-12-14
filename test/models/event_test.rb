require "test_helper"

class EventTest < ActiveSupport::TestCase
  test "attendance groups active participants by their reply to the final plan" do
    travel_to Date.new(2027, 1, 1)
    event = finalized_event
    ana, ben, cy, dee = %w[Ana Ben Cy Dee].map { |name| event.participants.create!(name: name) }
    ana.update!(rsvp: :going)
    ben.update!(rsvp: :maybe)
    cy.update!(rsvp: :not_going)
    event.participants.create!(name: "Eve", access_revoked_at: Time.current).update!(rsvp: :going)

    attendance = event.attendance

    assert_equal [ana], attendance[:going]
    assert_equal [ben], attendance[:maybe]
    assert_equal [cy], attendance[:not_going]
    assert_equal [dee], attendance[:no_reply]
  end

  test "selectable dates are the planning window, starting today once it has begun" do
    travel_to Date.new(2027, 1, 1)
    event = create_event

    assert_equal Date.new(2027, 1, 10)..Date.new(2027, 1, 20), event.selectable_dates

    travel_to Date.new(2027, 1, 15)
    assert_equal Date.new(2027, 1, 15)..Date.new(2027, 1, 20), event.selectable_dates
  end

  test "free counts only count active participants" do
    travel_to Date.new(2027, 1, 1)
    event = create_event
    event.participants.create!(name: "Ana").availabilities.create!(available_on: Date.new(2027, 1, 15))
    ben = event.participants.create!(name: "Ben")
    ben.availabilities.create!(available_on: Date.new(2027, 1, 15))
    ben.availabilities.create!(available_on: Date.new(2027, 1, 12))
    revoked = event.participants.create!(name: "Eve", access_revoked_at: Time.current)
    revoked.availabilities.create!(available_on: Date.new(2027, 1, 15))

    assert_equal({ Date.new(2027, 1, 15) => 2, Date.new(2027, 1, 12) => 1 }, event.free_counts)
  end

  private

  # Skips the final-plan validations, like the controller tests do.
  def finalized_event
    event = create_event
    activity = event.activities.create!(title: "Bowling")
    event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                         scheduled_at: Time.zone.local(2027, 1, 15, 19))
    event
  end
end
