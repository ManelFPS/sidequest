require "test_helper"

class AiReplyJobTest < ActiveJob::TestCase
  # AiChatResponder is replaced by a fake, so the real AI is never called.
  setup do
    @ai_chat = AiChat.create!(event: create_event)
    @message = @ai_chat.ai_messages.create!(role: "user", content: "Ideas?")
  end

  test "saves the AI reply as an assistant message" do
    fake_responder = Minitest::Mock.new
    fake_responder.expect(:reply_to, "Try bowling!", [@message])
    fake_responder.expect(:suggestions, [])

    AiChatResponder.stub(:new, fake_responder) do
      AiReplyJob.perform_now(@message)
    end

    assert_equal ["assistant", "Try bowling!"], @ai_chat.ai_messages.last.values_at(:role, :content)
    fake_responder.verify
  end

  test "posts a fallback reply when the AI fails" do
    failing_responder = Object.new
    def failing_responder.reply_to(_message) = raise(RubyLLM::Error, "API down")

    AiChatResponder.stub(:new, failing_responder) do
      AiReplyJob.perform_now(@message)
    end

    assert_equal AiReplyJob::FALLBACK_REPLY, @ai_chat.ai_messages.last.content
  end
end
