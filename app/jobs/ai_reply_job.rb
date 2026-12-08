class AiReplyJob < ApplicationJob
  queue_as :default

  def perform(user_message)
    chat = user_message.ai_chat
    reply = AiChatResponder.new(chat).reply_to(user_message)
    chat.ai_messages.create!(role: "assistant", content: reply)
  end
end
