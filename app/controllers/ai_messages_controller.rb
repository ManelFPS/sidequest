class AiMessagesController < ApplicationController
  before_action :set_event_and_chat
  before_action :ensure_event_open

  def create
    @ai_message = @ai_chat.ai_messages.new(ai_message_params.merge(role: "user"))

    if @ai_message.save
      AiReplyJob.perform_later(@ai_message)
      redirect_to event_ai_chat_path(@event), status: :see_other
    else
      render "ai_chats/show", status: :unprocessable_entity
    end
  end

  private

  # The AI chat is private to the organizer, so only their own events are allowed.
  def set_event_and_chat
    @event = current_user.events.find(params[:event_id])
    @ai_chat = @event.ai_chat
    return if @ai_chat

    redirect_to event_path(@event),
                alert: "No AI conversation has been created yet.",
                status: :see_other
  end

  def ensure_event_open
    return unless @event.final_plan?

    redirect_to event_path(@event),
                alert: "This event has already been finalized.",
                status: :see_other
  end

  def ai_message_params
    params.require(:ai_message).permit(:content)
  end
end
