class GroupsController < ApplicationController
  before_action :set_group, only: %i[show edit update destroy]

  def index
    current_user.events.complete_past!
    # Upcoming events are on Home (pages#home); My groups is only the groups.
    @groups = current_user.groups.includes(:events, :photo).order(:name)
  end

  def show
    @group.events.complete_past!
    # Loaded up front so each event row doesn't run its own queries.
    @events = @group.events.includes(:participants, :polls, :selected_activity).order(created_at: :desc)
  end

  def new
    @group = current_user.groups.build
  end

  def create
    @group = current_user.groups.build(group_params)

    if @group.save
      # A new group is empty: go straight on to planning its first event.
      redirect_to new_group_event_path(@group), notice: "Group created. Now plan your first event."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @group.update(group_params)
      redirect_to @group, notice: "Group updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @group.destroy!

    redirect_to groups_path, notice: "Group deleted.", status: :see_other
  end

  private

  def set_group
    @group = current_user.groups.find(params[:id])
  end

  def group_params
    attributes = params.require(:group).permit(:name, :picture, :photo_upload)
    # Choosing a ready-made picture removes the uploaded photo.
    attributes[:remove_photo] = attributes[:picture].present? && attributes[:photo_upload].blank?
    attributes
  end
end
