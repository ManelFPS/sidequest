# Organizer side: create and delete polls. Results are shown on the event page.
class PollsController < ApplicationController
  before_action :set_event
  before_action :ensure_event_open

  def new
    kind = Poll.kinds.key?(params[:kind]) ? params[:kind] : "activities"
    @poll = @event.polls.build(kind: kind)
    @poll.question = @poll.dates? ? "When suits you best?" : "Which activity do you prefer?"
  end

  def create
    @poll = @event.polls.build(poll_params)
    build_options

    if @poll.save
      redirect_to_event notice: "Poll created. Participants can now vote from their invite link."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    @event.polls.find(params[:id]).destroy
    redirect_to_event notice: "Poll deleted."
  end

  private

  # The options arrive as plain lists (checked activities, or date/time fields),
  # so they're built here. Saving the poll saves and validates them too.
  def build_options
    if @poll.activities?
      ids = Array(params.dig(:poll, :activity_ids)).compact_blank
      @event.activities.published.where(id: ids).order(:title).each do |activity|
        @poll.poll_options.build(activity: activity)
      end
    elsif @poll.dates?
      Array(params.dig(:poll, :starts_at)).compact_blank.uniq.each do |starts_at|
        @poll.poll_options.build(starts_at: starts_at)
      end
    end
  end

  def redirect_to_event(**flash)
    redirect_to event_path(@event), status: :see_other, **flash
  end

  def set_event
    @event = current_user.events.find(params[:event_id])
  end

  def poll_params
    params.require(:poll).permit(:question, :kind)
  end

  def ensure_event_open
    return unless @event.final_plan?

    redirect_to_event alert: "This event has already been finalized."
  end
end
