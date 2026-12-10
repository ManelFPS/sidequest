class AiChatsController < ApplicationController
  before_action :set_event
  before_action :ensure_event_open

  def show
    # A GET must not create records: the "Ask SideKick" button POSTs to #create.
    @ai_chat = @event.ai_chat

    if @ai_chat.nil?
      redirect_to event_path(@event), alert: "No AI conversation has been created yet."
      return
    end

    @ai_message = AiMessage.new
  end

  def retry_reply
    @ai_chat = @event.ai_chat
    last_message = @ai_chat&.ai_messages&.last

    if last_message&.role == "user"
      last_message.touch # resets updated_at → page shows "thinking" again
      AiReplyJob.perform_later(last_message)
    end

    redirect_to event_ai_chat_path(@event)
  end

  def create
    @ai_chat = AiChat.find_or_create_by!(event: @event)

    redirect_to event_ai_chat_path(@event),
                status: :see_other
  end

  private

  def set_event
    @event = current_user.events.find(params[:event_id])
  end

  def ensure_event_open
    return unless @event.final_plan?

    redirect_to event_path(@event),
                alert: "This event has already been finalized.",
                status: :see_other
  end
end
