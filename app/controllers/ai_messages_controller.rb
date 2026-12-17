class AiMessagesController < ApplicationController
  before_action :set_event
  before_action :ensure_event_open
  before_action :set_ai_chat
  # Each question is a paid OpenAI call and anyone can sign up: far above normal use.
  rate_limit to: 10, within: 1.minute, by: -> { current_user.id }, store: SIDEKICK_LIMITS,
             with: -> { too_many_questions }
  rate_limit to: 60, within: 1.hour, by: -> { current_user.id }, store: SIDEKICK_LIMITS,
             with: -> { too_many_questions }, name: "hourly"

  def create
    @ai_message = @ai_chat.ai_messages.new(ai_message_params.merge(role: "user"))

    if @ai_message.save
      AiReplyJob.perform_later(@ai_message)

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.append("messages", partial: "ai_messages/ai_message", locals: { ai_message: @ai_message }),
            turbo_stream.remove("sidekick_empty"),   # hide the suggestions after the first question
            turbo_stream.update("chat_errors", "")   # clear old errors
          ]
        end
        format.html { redirect_to event_ai_chat_path(@event) }
      end
    else
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update("chat_errors", @ai_message.errors.full_messages.to_sentence),
                 status: :unprocessable_entity
        end
        format.html { redirect_to event_ai_chat_path(@event), alert: @ai_message.errors.full_messages.to_sentence }
      end
    end
  end

  private

  def too_many_questions
    message = "That's a lot of questions at once. Give SideKick a minute, then ask again."
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.update("chat_errors", message), status: :too_many_requests
      end
      format.html { redirect_to event_ai_chat_path(params[:event_id]), alert: message }
    end
  end

  # The AI chat is private to the organizer, so only their own events are allowed
  # (not accessible_events, which also includes events they're a participant in).
  def set_event
    @event = current_user.events.find(params[:event_id])
  end

  # Finalized events are locked; checked before the chat can be auto-created.
  def ensure_event_open
    return unless @event.final_plan?

    redirect_to event_path(@event),
                alert: "This quest has already been finalized.",
                status: :see_other
  end

  # Creating the chat here is fine: this is a POST.
  def set_ai_chat
    @ai_chat = @event.ai_chat || @event.create_ai_chat!
  end

  def ai_message_params
    params.require(:ai_message).permit(:content)
  end
end
