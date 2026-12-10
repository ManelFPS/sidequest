require "test_helper"

class AvailabilityTest < ActiveSupport::TestCase
  setup do
    travel_to Date.new(2027, 1, 1)
    @participant = create_event.participants.create!(name: "Sam")
  end

  # The test event's planning window is 10–20 January 2027.
  test "accepts the first and last day of the planning window" do
    assert @participant.availabilities.build(available_on: Date.new(2027, 1, 10)).valid?
    assert @participant.availabilities.build(available_on: Date.new(2027, 1, 20)).valid?
  end

  test "rejects dates outside the planning window" do
    refute @participant.availabilities.build(available_on: Date.new(2027, 1, 9)).valid?
    refute @participant.availabilities.build(available_on: Date.new(2027, 1, 21)).valid?
  end

  test "rejects past days, even inside the planning window" do
    travel_to Date.new(2027, 1, 15)

    refute @participant.availabilities.build(available_on: Date.new(2027, 1, 12)).valid?
    assert @participant.availabilities.build(available_on: Date.new(2027, 1, 15)).valid?
  end

  test "a saved date that is now in the past doesn't block saving" do
    availability = @participant.availabilities.create!(available_on: Date.new(2027, 1, 12))
    travel_to Date.new(2027, 1, 15)

    assert availability.valid?
  end

  test "rejects a duplicate date for the same participant" do
    @participant.availabilities.create!(available_on: Date.new(2027, 1, 12))

    refute @participant.availabilities.build(available_on: Date.new(2027, 1, 12)).valid?
  end
end
