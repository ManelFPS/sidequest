require "test_helper"

class AvailabilityTest < ActiveSupport::TestCase
  setup do
    @participant = create_event.participants.create!(name: "Sam")
  end

  test "accepts a date inside the event window, including the edges" do
    assert @participant.availabilities.build(available_on: Date.new(2027, 1, 10)).valid?
    assert @participant.availabilities.build(available_on: Date.new(2027, 1, 20)).valid?
  end

  test "rejects a date outside the event window" do
    availability = @participant.availabilities.build(available_on: Date.new(2027, 1, 21))

    refute availability.valid?
    assert availability.errors[:available_on].any?
  end

  test "rejects a duplicate date for the same participant" do
    @participant.availabilities.create!(available_on: Date.new(2027, 1, 12))

    refute @participant.availabilities.build(available_on: Date.new(2027, 1, 12)).valid?
  end
end
