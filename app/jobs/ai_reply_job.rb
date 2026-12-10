class AiReplyJob < ApplicationJob
  queue_as :default

  def perform(user_message)
    chat = user_message.ai_chat
    reply = AiChatResponder.new(chat).reply_to(user_message)
    chat.ai_messages.create!(role: "assistant", content: reply)
  rescue StandardError => e
    Rails.logger.error("AiReplyJob failed: #{e.class} – #{e.message}\n#{e.backtrace.first(5).join("\n")}")

    content =
      if Rails.env.development?
        "⚠️ #{e.class}: #{e.message}"
      else
        "Sorry, something went wrong on my side. Please try again."
      end

    user_message.ai_chat.ai_messages.create!(role: "assistant", content: content)
  end
end
