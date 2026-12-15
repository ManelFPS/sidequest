class AiReplyJob < ApplicationJob
  queue_as :default

  FALLBACK_REPLY = "Sorry, something went wrong on my side. Please try again.".freeze

  def perform(user_message)
    chat = user_message.ai_chat
    responder = AiChatResponder.new(chat)
    reply = responder.reply_to(user_message)

    chat.ai_messages.create!(
      role: "assistant",
      content: reply,
      suggestions: responder.suggestions
    )
  rescue StandardError => e
    Sentry.capture_exception(e) # the guest-facing reply hides the error, so report it (production only)
    Rails.logger.error("AiReplyJob failed: #{e.class} – #{e.message}\n#{e.backtrace.first(5).join("\n")}")

    # In development show the real error; everywhere else a friendly message.
    content = Rails.env.development? ? "⚠️ #{e.class}: #{e.message}" : FALLBACK_REPLY

    user_message.ai_chat.ai_messages.create!(role: "assistant", content: content)
  end
end
