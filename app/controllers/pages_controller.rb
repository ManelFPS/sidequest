class PagesController < ApplicationController
  skip_before_action :authenticate_user!, only: [:home]

  def home
    return unless user_signed_in?

    current_user.events.complete_past! # same as My groups: past plans show as Completed
    # Most recently active first (newest quest, or the group itself if it has none), so the
    # group you're planning in is among the 4 shown. My groups stays alphabetical.
    @groups = current_user.groups.includes(:events, :photo)
                          .sort_by { |group| group.events.map(&:created_at).max || group.created_at }
                          .reverse

    @upcoming_events = current_user.events
                                   .where("latest_date >= ? OR scheduled_at >= ?", Date.current, Time.current)
                                   .includes(:group, :participants, :polls, :selected_activity)
                                   .order(Arel.sql("COALESCE(scheduled_at, earliest_date::timestamp) ASC"))
    @next_event = @upcoming_events.first
  end
end
