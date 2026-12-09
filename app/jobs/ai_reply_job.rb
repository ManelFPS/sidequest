# app/jobs/ai_reply_job.rb
class AiReplyJob < ApplicationJob
  queue_as :default

  FALLBACK_REPLY = "Sorry, the AI assistant is not available right now. Please try again.".freeze

  def perform(user_message)
    chat = user_message.ai_chat
    reply = AiChatResponder.new(chat).reply_to(user_message)
    chat.ai_messages.create!(role: "assistant", content: reply)
  rescue StandardError => e
    Rails.logger.error("AiReplyJob failed: #{e.class} – #{e.message}")
    chat.ai_messages.create!(
      role: "assistant",
      content: "Sorry, something went wrong on my side. Please try again."
    )
  end
end
