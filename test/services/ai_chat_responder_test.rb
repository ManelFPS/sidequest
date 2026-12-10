require "test_helper"

class AiChatResponderTest < ActiveSupport::TestCase
  # Only builds the system prompt: no AI call is made.
  test "the system prompt contains the event dates and participant details" do
    travel_to Date.new(2027, 1, 1)
    event = create_event
    participant = event.participants.create!(name: "Sam", budget: 30, preferred_location: "Lisbon")
    participant.availabilities.create!(available_on: Date.new(2027, 1, 12))

    prompt = AiChatResponder.new(AiChat.create!(event: event)).send(:system_prompt)

    assert_includes prompt, "Possible dates: Sun, 10 Jan 2027 to Wed, 20 Jan 2027"
    assert_includes prompt, "Scheduled for: not scheduled yet"
    assert_includes prompt, "preferred location: Lisbon"
    assert_includes prompt, "available on: Tue, 12 Jan 2027"
  end
end
