class AiReplyJob < ApplicationJob
  queue_as :default

  FALLBACK_REPLY = "Sorry, the AI assistant is not available right now. Please try again.".freeze

  def perform(user_message)
    chat = user_message.ai_chat
    reply = AiChatResponder.new(chat).reply_to(user_message)
    chat.ai_messages.create!(role: "assistant", content: reply)
  rescue RubyLLM::Error => e
    # Without this the organizer would wait forever for a reply that never comes.
    Rails.logger.error("AI reply failed for AiMessage #{user_message.id}: #{e.message}")
    chat.ai_messages.create!(role: "assistant", content: FALLBACK_REPLY)
  end
end
