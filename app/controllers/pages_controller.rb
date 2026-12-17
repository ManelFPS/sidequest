class PagesController < ApplicationController
  skip_before_action :authenticate_user!, only: [:home]

  def home
    return unless user_signed_in?

    current_user.events.complete_past! # same as My groups: past plans show as Completed
    @groups = current_user.groups.includes(:events, :photo).order(:name)

    @upcoming_events = current_user.events
                                   .where("latest_date >= ? OR scheduled_at >= ?", Date.current, Time.current)
                                   .includes(:group, :participants, :polls, :selected_activity)
                                   .order(Arel.sql("COALESCE(scheduled_at, earliest_date::timestamp) ASC"))
    @next_event = @upcoming_events.first
  end
end
