class ActivitiesController < ApplicationController
  before_action :set_event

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

  private

  def set_event
    @event = current_user.events.find(params[:event_id])
  end

  def activity_params
    params.require(:activity).permit(
      :title,
      :description,
      :location,
      :price
    )
  end
end
