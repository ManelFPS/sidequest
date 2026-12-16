require "test_helper"

# Each event has its own currency (default euros): prices and budgets show its symbol everywhere.
class EventCurrencyTest < ActionDispatch::IntegrationTest
  setup do
    @event = create_event
  end

  test "events default to euros and only accept known currencies" do
    assert_equal "EUR", @event.currency
    assert_equal "€12.50", @event.format_money(12.5)

    @event.currency = "XYZ"
    assert_not @event.valid?
  end

  test "the organizer creates a dollar event and sees dollar prices" do
    sign_in @event.organizer
    group = @event.group

    get new_group_event_path(group)
    assert_select "select[name='event[currency]'] option[value=USD]", text: "$ USD"

    post group_events_path(group), params: { event: {
      name: "NYC weekend", earliest_date: "2027-01-10", latest_date: "2027-01-12", currency: "USD"
    } }
    nyc = group.events.find_by!(name: "NYC weekend")
    assert_equal "USD", nyc.currency

    get new_event_activity_path(nyc)
    assert_select "label", text: /Price per person \(\$\)/

    nyc.activities.create!(title: "Bowling", price: 12)
    get event_path(nyc)
    assert_select "body", text: /\$12 per person/
    assert_no_match(/€/, response.body)
  end

  test "a guest of a dollar event sees their budget in dollars" do
    @event.update!(currency: "USD")
    sam = @event.participants.create!(name: "Sam", budget: 30)

    post guest_invitation_path(token: sam.token)
    get guests_event_participant_path(@event)

    assert_select "dt + dd", text: "$30" # Budget
  end

  test "SideKick's prompt uses the event's currency" do
    @event.update!(currency: "USD")
    @event.participants.create!(name: "Sam", budget: 30)

    prompt = AiChatResponder.new(AiChat.create!(event: @event)).send(:system_prompt)

    assert_includes prompt, "Price limit per person: $30"
    assert_not_includes prompt, "€"
  end
end
