class GroupsController < ApplicationController
  def index
    @groups = current_user.groups
  end

  def show
    @group = current_user.groups.find(params[:id])
  end

  def new
    @group = current_user.groups.build
  end

  def create
    @group = current_user.groups.build(group_params)

    if @group.save
      redirect_to @group, notice: "Group was successfully created!"
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @group = current_user.groups.find(params[:id])
  end

  def update
    @group = current_user.groups.find(params[:id])

    if @group.update(group_params)
      redirect_to @group, notice: "Group was successfully updated!"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @group = current_user.groups.find(params[:id])
    @group.destroy

    redirect_to groups_path, notice: "Group was successfully deleted!"
  end

  private

  def group_params
    params.require(:group).permit(:name)
  end
end
