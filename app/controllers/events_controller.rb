class EventsController < ApplicationController
  before_action :set_group, only: %i[new create]
  # destroy and reopen are left out of ensure_event_open on purpose: they're for finalized events too.
  before_action :set_event, only: %i[show edit update finalize reopen destroy]
  before_action :ensure_event_open, only: %i[edit update finalize]

  def new
    @event = @group.events.build
  end

  def create
    @event = @group.events.build(event_params)

    if @event.save
      redirect_to event_path(@event), notice: "Event created successfully."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
    @event.complete_if_past!
  end

  def edit
  end

  def update
    if @event.update(event_params)
      redirect_to event_path(@event),
                  notice: "Event updated successfully.",
                  status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def finalize
    @event.assign_attributes(finalization_params)
    @event.status = :finalized

    if @event.save
      redirect_to event_path(@event),
                  notice: "Event finalized successfully.",
                  status: :see_other
    else
      @event.status = @event.status_in_database
      render :show, status: :unprocessable_entity
    end
  end

  # Undo "finalize": back to open, RSVP replies cleared, everything else kept (Event#reopen!).
  def reopen
    unless @event.finalized?
      return redirect_to event_path(@event), alert: "Only a finalized event can be reopened.", status: :see_other
    end

    @event.reopen!
    redirect_to event_path(@event), status: :see_other,
                notice: "The event is open again. Voting has reopened and guests' replies were cleared. " \
                        "Make it final is filled in again, with the group's best pick if there is one."
  end

  # Everything in the event (participants, activities, polls, votes, SideKick chat) goes with it.
  def destroy
    group = @event.group
    @event.destroy!

    redirect_to group_path(group), notice: "Event deleted.", status: :see_other
  end

  private

  def set_group
    @group = current_user.groups.find(params[:group_id])
  end

  def set_event
    @event = current_user.events.find(params[:id])
  end

  def ensure_event_open
    return unless @event.final_plan?

    redirect_to event_path(@event),
                alert: "This event has already been finalized.",
                status: :see_other
  end

  def event_params
    params.require(:event).permit(
      :name,
      :description,
      :earliest_date,
      :latest_date,
      :currency
    )
  end

  def finalization_params
    params.require(:event).permit(
      :selected_activity_id,
      :scheduled_at
    )
  end
end
