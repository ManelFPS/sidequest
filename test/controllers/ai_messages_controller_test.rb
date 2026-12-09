require "test_helper"

class AiMessagesControllerTest < ActionDispatch::IntegrationTest
  # Integration tests only enqueue jobs, so the real AI is never called here.
  setup do
    travel_to Date.new(2027, 1, 1)
    @organizer = create_organizer
    @event = create_event(user: @organizer)
    @ai_chat = AiChat.create!(event: @event)
  end

  test "the organizer sends a message and an AI reply is queued" do
    sign_in @organizer

    assert_difference -> { @ai_chat.ai_messages.count }, 1 do
      assert_enqueued_with(job: AiReplyJob) do
        post event_ai_chat_ai_messages_path(@event), params: { ai_message: { content: "Ideas?" } }
      end
    end

    assert_redirected_to event_ai_chat_path(@event)
    assert_response :see_other
    assert_equal "user", @ai_chat.ai_messages.last.role
  end

  test "a blank message is rejected" do
    sign_in @organizer

    assert_no_difference -> { AiMessage.count } do
      post event_ai_chat_ai_messages_path(@event), params: { ai_message: { content: "" } }
    end

    assert_response :unprocessable_entity
  end

  test "a registered participant cannot post to the organizer's chat" do
    guest_user = create_organizer(email: "guest@example.com")
    @event.participants.create!(name: "Guest", user: guest_user)
    sign_in guest_user

    assert_no_difference -> { AiMessage.count } do
      post event_ai_chat_ai_messages_path(@event), params: { ai_message: { content: "Hi" } }
    end

    assert_response :not_found
  end

  test "a finalized event does not accept messages" do
    @event.update_column(:status, Event.statuses[:finalized])
    sign_in @organizer

    assert_no_difference -> { AiMessage.count } do
      post event_ai_chat_ai_messages_path(@event), params: { ai_message: { content: "Hi" } }
    end

    assert_redirected_to event_path(@event)
  end

  test "without a chat the organizer is sent back to the event" do
    @ai_chat.destroy
    sign_in @organizer

    post event_ai_chat_ai_messages_path(@event), params: { ai_message: { content: "Hi" } }

    assert_redirected_to event_path(@event)
  end
end
