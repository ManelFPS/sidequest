class EventsController < ApplicationController
  before_action :set_group, only: %i[new create]
  before_action :set_event, only: %i[show edit update]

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
  end

  def edit
  end

  def update
    if @event.update(event_params)
      redirect_to event_path(@event), notice: "Event updated successfully."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def set_group
    @group = current_user.groups.find(params[:group_id])
  end

  def set_event
    @event = current_user.events.find(params[:id])
  end

  def event_params
    params.require(:event).permit(
      :name,
      :description,
      :earliest_date,
      :latest_date
    )
  end
end
