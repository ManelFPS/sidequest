require "test_helper"

class AiChatsControllerTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Date.new(2027, 1, 1)
    @organizer = create_organizer
    @event = create_event(user: @organizer)
    sign_in @organizer
  end

  test "opening the chat page doesn't create a chat" do
    get event_ai_chat_path(@event)

    assert_redirected_to event_path(@event)
    assert_nil @event.reload.ai_chat
  end

  test "the Ask SideKick button creates the chat and opens it" do
    post event_ai_chat_path(@event)

    assert_redirected_to event_ai_chat_path(@event)
    follow_redirect!
    assert_response :success
    assert_select "#chat_errors"
    assert_select "a[href='#{event_path(@event)}']", text: "← #{@event.name}"
  end

  test "the add button on a suggestion card adds the activity once" do
    chat = AiChat.create!(event: @event)
    card = { "title" => "Picnic in the park", "description" => "Bring snacks", "location" => "Lisbon",
             "price" => 5.0, "reasoning" => "Cheap and outdoors", "category" => "outdoors", "added" => false }
    message = chat.ai_messages.create!(role: "assistant", content: "Here's an idea:", suggestions: [card])

    get event_ai_chat_path(@event)
    assert_select ".chat-suggestion .icon-tile.icon-tile--mint[title=?] svg", "Outdoors & nature"

    assert_difference -> { @event.activities.count }, 1 do
      post add_suggestion_event_ai_chat_path(@event), params: { message_id: message.id, index: 0 }
      post add_suggestion_event_ai_chat_path(@event), params: { message_id: message.id, index: 0 }
    end

    assert @event.activities.last.ai?
    assert_equal "outdoors", @event.activities.last.category
    assert message.reload.suggestions.first["added"]
  end

  test "each idea in the side panel has a bin that deletes it, wired to its animation" do
    AiChat.create!(event: @event)
    bowling = @event.activities.create!(title: "Bowling")

    get event_ai_chat_path(@event)

    assert_select "aside[data-controller=idea-bin][data-action*='turbo:before-stream-render@document->idea-bin#hold']" do
      assert_select "#sidekick_activities form[action='#{event_activity_path(@event, bowling)}']" do
        assert_select "button.sidekick__delete[aria-label='Remove Bowling'] .bin-lid"
      end
    end
  end
end
