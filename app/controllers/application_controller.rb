class ApplicationController < ActionController::Base
  before_action :authenticate_user!

  private

  def after_sign_in_path_for(resource)
    stored_location_for(resource) || groups_path
  end

  def accessible_events
    Event.left_joins(:group, :participants)
         .where("groups.user_id = :id OR participants.user_id = :id", id: current_user.id)
         .distinct
  end
end
