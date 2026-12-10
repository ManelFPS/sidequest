class ActivitiesController < ApplicationController
  before_action :set_event
  before_action :ensure_event_open
  before_action :set_activity, only: %i[edit update destroy publish unpublish]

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

  def destroy
    if @event.selected_activity_id == @activity.id
      redirect_to_event alert: "You cannot delete the selected activity."
    elsif @activity.destroy
      redirect_to_event notice: "Activity deleted successfully."
    else
      redirect_to_event alert: "The activity could not be deleted."
    end
  end

  def publish
    if @activity.update(published: true)
      redirect_to_event notice: "Activity published successfully."
    else
      redirect_to_event alert: "The activity could not be published."
    end
  end

  def unpublish
    if @event.selected_activity_id == @activity.id
      redirect_to_event alert: "You cannot unpublish the selected activity."
    elsif @activity.poll_options.exists?
      redirect_to_event alert: "This activity is in a poll. Delete the poll first."
    elsif @activity.update(published: false)
      redirect_to_event notice: "Activity unpublished successfully."
    else
      redirect_to_event alert: "The activity could not be unpublished."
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
      :price
    )
  end

  def ensure_event_open
    return unless @event.final_plan?

    redirect_to_event alert: "This event has already been finalized."
  end
end
