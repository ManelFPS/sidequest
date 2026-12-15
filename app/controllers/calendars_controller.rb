# "Add to calendar" on the final plan. Guests have no account, so the link itself is
# the key: a signed event id that expires (made in events/_finalized_plan).
class CalendarsController < ApplicationController
  skip_before_action :authenticate_user!

  def show
    event = Event.find_signed(params[:id], purpose: :calendar)
    return head :not_found unless event&.final_plan?

    send_data EventCalendarFile.new(event).to_s, type: "text/calendar; charset=utf-8",
                                                 disposition: "inline", filename: "sidequest.ics"
  end
end
