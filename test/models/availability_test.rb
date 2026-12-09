require "test_helper"

class AvailabilityTest < ActiveSupport::TestCase
  setup do
    travel_to Date.new(2027, 1, 1)
    @participant = create_event.participants.create!(name: "Sam")
  end

  test "selectable dates run from today to 3 months ahead" do
    assert_equal Date.new(2027, 1, 1)..Date.new(2027, 4, 1), Availability.selectable_dates
  end

  test "accepts today and the last day of the window" do
    assert @participant.availabilities.build(available_on: Date.new(2027, 1, 1)).valid?
    assert @participant.availabilities.build(available_on: Date.new(2027, 4, 1)).valid?
  end

  test "accepts dates outside the event's own range" do
    assert @participant.availabilities.build(available_on: Date.new(2027, 2, 15)).valid?
  end

  test "rejects past dates and dates more than 3 months ahead" do
    refute @participant.availabilities.build(available_on: Date.new(2026, 12, 31)).valid?
    refute @participant.availabilities.build(available_on: Date.new(2027, 4, 2)).valid?
  end

  test "a saved date that is now in the past doesn't block saving" do
    availability = @participant.availabilities.create!(available_on: Date.new(2027, 1, 5))
    travel_to Date.new(2027, 1, 10)

    assert availability.valid?
  end

  test "rejects a duplicate date for the same participant" do
    @participant.availabilities.create!(available_on: Date.new(2027, 1, 12))

    refute @participant.availabilities.build(available_on: Date.new(2027, 1, 12)).valid?
  end
end
