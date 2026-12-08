class AiMessagesController < ApplicationController
  before_action :set_event_and_chat

  def create
    @ai_message = @ai_chat.ai_messages.new(ai_message_params.merge(role: "user"))

    if @ai_message.save
      AiReplyJob.perform_later(@ai_message)
      redirect_to event_ai_chat_path(@event, @ai_chat)
    else
      render "ai_chats/show", status: :unprocessable_entity
    end
  rescue RubyLLM::Error => e
    Rails.logger.error("AI error: #{e.message}")
    redirect_to event_ai_chat_path(@event, @ai_chat),
                alert: "The AI assistant is not available right now. Please try again."
  end

  private

  def set_event_and_chat
    @event = accessible_events.find(params[:event_id])
    @ai_chat = @event.ai_chats.find(params[:ai_chat_id])
  end

  def ai_message_params
    params.require(:ai_message).permit(:content)
  end
end
