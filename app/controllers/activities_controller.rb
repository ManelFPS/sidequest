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
      redirect_to event_path(@event), notice: "Activity updated successfully.",
                                     status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    if @event.selected_activity_id == @activity.id
      redirect_to event_path(@event),
                  alert: "You cannot delete the selected activity.",
                  status: :see_other
    elsif @activity.destroy
      redirect_to event_path(@event),
                  notice: "Activity deleted successfully.",
                  status: :see_other
    else
      redirect_to event_path(@event),
                  alert: "The activity could not be deleted.",
                  status: :see_other
    end
  end

  def publish
    if @activity.update(published: true)
      redirect_to event_path(@event),
                  notice: "Activity published successfully.",
                  status: :see_other
    else
      redirect_to event_path(@event),
                  alert: "The activity could not be published.",
                  status: :see_other
    end
  end

  def unpublish
    if @event.selected_activity_id == @activity.id
      redirect_to event_path(@event),
                  alert: "You cannot unpublish the selected activity.",
                  status: :see_other
    elsif @activity.update(published: false)
      redirect_to event_path(@event),
                  notice: "Activity unpublished successfully.",
                  status: :see_other
    else
      redirect_to event_path(@event),
                  alert: "The activity could not be unpublished.",
                  status: :see_other
    end
  end

  private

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

    redirect_to event_path(@event),
                alert: "This event has already been finalized.",
                status: :see_other
  end
end
