require "test_helper"

class EventTest < ActiveSupport::TestCase
  test "attendance groups participants by availability on the scheduled date" do
    travel_to Date.new(2027, 1, 1)
    event = create_event
    event.scheduled_at = Time.zone.local(2027, 1, 15, 19)

    free = event.participants.create!(name: "Ana", submitted_at: Time.current)
    free.availabilities.create!(available_on: Date.new(2027, 1, 15))
    busy = event.participants.create!(name: "Ben", submitted_at: Time.current)
    busy.availabilities.create!(available_on: Date.new(2027, 1, 12))
    answered_no_dates = event.participants.create!(name: "Cy", submitted_at: Time.current)
    silent = event.participants.create!(name: "Dee")
    revoked = event.participants.create!(name: "Eve", access_revoked_at: Time.current)
    revoked.availabilities.create!(available_on: Date.new(2027, 1, 15))

    attendance = event.attendance

    assert_equal [free], attendance[:available]
    assert_equal [busy, answered_no_dates], attendance[:unavailable]
    assert_equal [silent], attendance[:no_response]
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
end
