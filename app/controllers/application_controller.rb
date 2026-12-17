class ApplicationController < ActionController::Base
  # Counters for SideKick's rate limits (AiMessagesController, AiChatsController#retry_reply).
  # Its own store because Rails.cache is a null store in tests. One per server process: enough
  # to stop a script from running up the OpenAI bill.
  SIDEKICK_LIMITS = ActiveSupport::Cache::MemoryStore.new

  before_action :authenticate_user!

  private

  def after_sign_in_path_for(resource)
    stored_location_for(resource) || root_path
  end

  def accessible_events
    Event.left_joins(:group, :participants)
         .where("groups.user_id = :id OR participants.user_id = :id", id: current_user.id)
         .distinct
  end
end
