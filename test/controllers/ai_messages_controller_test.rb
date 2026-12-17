require "test_helper"

class AiMessagesControllerTest < ActionDispatch::IntegrationTest
  # Integration tests only enqueue jobs, so the real AI is never called here.
  # The chat form submits through Turbo, which asks for a Turbo Stream response.
  TURBO_STREAM = { "Accept" => "text/vnd.turbo-stream.html, text/html" }.freeze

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
        post event_ai_chat_ai_messages_path(@event), params: { ai_message: { content: "Ideas?" } }, headers: TURBO_STREAM
      end
    end

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_equal "user", @ai_chat.ai_messages.last.role
  end

  test "more than 10 questions a minute are refused before they reach OpenAI" do
    sign_in @organizer
    ApplicationController::SIDEKICK_LIMITS.clear

    10.times do
      post event_ai_chat_ai_messages_path(@event), params: { ai_message: { content: "Ideas?" } }, headers: TURBO_STREAM
    end

    assert_no_enqueued_jobs(only: AiReplyJob) do
      post event_ai_chat_ai_messages_path(@event), params: { ai_message: { content: "Ideas?" } }, headers: TURBO_STREAM
    end
    assert_response :too_many_requests
    assert_match "Give SideKick a minute", response.body

    travel 61.seconds
    post event_ai_chat_ai_messages_path(@event), params: { ai_message: { content: "Ideas?" } }, headers: TURBO_STREAM
    assert_response :success
  ensure
    ApplicationController::SIDEKICK_LIMITS.clear
  end

  test "a blank message is rejected with an error" do
    sign_in @organizer

    assert_no_difference -> { AiMessage.count } do
      post event_ai_chat_ai_messages_path(@event), params: { ai_message: { content: "" } }, headers: TURBO_STREAM
    end

    assert_response :unprocessable_entity
    assert_match "chat_errors", response.body
    assert_match "Content can't be blank", response.body
  end

  test "a registered participant cannot post to the organizer's chat" do
    guest_user = create_organizer(email: "guest@example.com")
    @event.participants.create!(name: "Guest", user: guest_user)
    sign_in guest_user

    assert_no_difference -> { AiMessage.count } do
      post event_ai_chat_ai_messages_path(@event), params: { ai_message: { content: "Hi" } }, headers: TURBO_STREAM
    end

    assert_response :not_found
  end

  test "a finalized event does not accept messages or get a chat" do
    @ai_chat.destroy
    @event.update_column(:status, Event.statuses[:finalized])
    sign_in @organizer

    assert_no_difference -> { AiMessage.count } do
      post event_ai_chat_ai_messages_path(@event), params: { ai_message: { content: "Hi" } }, headers: TURBO_STREAM
    end

    assert_redirected_to event_path(@event)
    assert_nil @event.reload.ai_chat
  end

  test "the first message creates the chat if it doesn't exist yet" do
    @ai_chat.destroy
    sign_in @organizer

    post event_ai_chat_ai_messages_path(@event), params: { ai_message: { content: "Hi" } }, headers: TURBO_STREAM

    assert_response :success
    assert_equal ["Hi"], @event.reload.ai_chat.ai_messages.map(&:content)
  end
end
