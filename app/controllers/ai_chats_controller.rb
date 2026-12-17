class AiChatsController < ApplicationController
  before_action :set_event
  before_action :ensure_event_open
  helper_method :organizer?
  # "Try again" also asks OpenAI, so it gets the same kind of limit as new questions.
  rate_limit to: 10, within: 1.minute, by: -> { current_user.id }, store: SIDEKICK_LIMITS, only: :retry_reply,
             with: -> { redirect_to event_ai_chat_path(params[:event_id]), alert: "Give SideKick a minute, then try again." }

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

  def add_suggestion
    @ai_chat = @event.ai_chat
    return head :not_found unless @ai_chat

    message = @ai_chat.ai_messages.find(params[:message_id])
    index = params[:index].to_i
    suggestion = message.suggestions[index]
    return head :unprocessable_entity if suggestion.nil? || suggestion["title"].blank?

    already_exists = @event.activities.where("LOWER(title) = ?", suggestion["title"].downcase).exists?

    unless already_exists
      @event.activities.create!(
        title: suggestion["title"],
        description: suggestion["description"],
        location: suggestion["location"],
        price: suggestion["price"],
        reasoning: suggestion["reasoning"],
        category: Activity.category_for(suggestion["category"]),
        source: :ai
      )
    end

    # Mark this card as added (new array, so Rails saves the change)
    updated = message.suggestions.map.with_index do |s, i|
      i == index ? s.merge("added" => true) : s
    end
    message.update!(suggestions: updated)

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(message, partial: "ai_messages/ai_message",
                                                           locals: { ai_message: message })
      end
      format.html { redirect_to event_ai_chat_path(@event) }
    end
  end

  def create
    @ai_chat = AiChat.create_or_find_by!(event: @event)

    redirect_to event_ai_chat_path(@event),
                status: :see_other
  end

  def clear
    unless organizer?
      redirect_to event_ai_chat_path(@event), alert: "Only the organizer can clear the chat."
      return
    end

    ai_chat = @event.ai_chat
    if ai_chat
      ai_chat.ai_messages.delete_all
      # Everyone who has the chat open reloads it and sees the empty chat
      Turbo::StreamsChannel.broadcast_refresh_to(ai_chat)
    end

    redirect_to event_ai_chat_path(@event), notice: "Chat cleared.", status: :see_other
  end

  private

  def set_event
    @event = current_user.events.find(params[:event_id])
  end

  def ensure_event_open
    return unless @event.final_plan?

    redirect_to event_path(@event),
                alert: "This quest has already been finalized.",
                status: :see_other
  end

  def organizer?
    @event.group.user_id == current_user.id
  end
end
