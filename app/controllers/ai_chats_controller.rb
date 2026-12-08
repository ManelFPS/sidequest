class AiChatsController < ApplicationController
  before_action :set_event

  def index
    @ai_chats = @event.ai_chats.order(created_at: :desc)
  end

  def show
    @ai_chat = @event.ai_chats.find(params[:id])
    @ai_message = AiMessage.new
  end

  def create
    @ai_chat = @event.ai_chats.create!
    redirect_to event_ai_chat_path(@event, @ai_chat)
  end

  private

  def set_event
    @event = accessible_events.find(params[:event_id])
  end
end
