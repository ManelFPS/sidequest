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
  end
end
