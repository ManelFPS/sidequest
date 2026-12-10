class ApplicationController < ActionController::Base
  before_action :authenticate_user!

  private

  def accessible_events
    Event.left_joins(:group, :participants)
         .where("groups.user_id = :id OR participants.user_id = :id", id: current_user.id)
         .distinct
  end
end
