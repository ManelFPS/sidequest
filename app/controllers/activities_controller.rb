class ActivitiesController < ApplicationController
  before_action :set_event
  before_action :ensure_event_open
  before_action :set_activity, only: %i[edit update destroy]

  def new
    @activity = @event.activities.build
  end

  def create
    @activity = @event.activities.build(activity_params)

    if @activity.save
      redirect_to event_path(@event), notice: "Activity added successfully."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @activity.update(activity_params)
      redirect_to_event notice: "Activity updated successfully."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # On an open event the selected activity can only be the kept choice of a reopened plan,
  # so it's cleared first (the foreign key would block the delete otherwise).
  def destroy
    deleted = Activity.transaction do
      @event.update_column(:selected_activity_id, nil) if @event.selected_activity_id == @activity.id
      @activity.destroy || raise(ActiveRecord::Rollback)
    end

    # Deleted from the Sidekick chat → stay in the chat, update the side panel
    # (if it failed, reload the chat with a warning instead of failing silently)
    if params[:from] == "chat"
      unless deleted
        return redirect_to event_ai_chat_path(@event), status: :see_other,
                                                       alert: "The activity could not be deleted."
      end

      render turbo_stream: turbo_stream.replace(
        "sidekick_activities",
        partial: "ai_chats/activities_card",
        locals: { event: @event.reload }
      )
      return
    end

    if deleted
      redirect_to_event notice: "Activity deleted successfully."
    else
      redirect_to_event alert: "The activity could not be deleted."
    end
  end

  private

  def redirect_to_event(**flash)
    redirect_to event_path(@event), status: :see_other, **flash
  end

  def set_event
    @event = current_user.events.find(params[:event_id])
  end

  def set_activity
    @activity = @event.activities.find(params[:id])
  end

  def activity_params
    params.require(:activity).permit(
      :title,
      :description,
      :location,
      :price,
      :category,
      :booking_url
    )
  end

  def ensure_event_open
    return unless @event.final_plan?

    redirect_to_event alert: "This event has already been finalized."
  end
end
