# Guest side: a guest suggests an activity idea while the event is open. The organizer
# still decides what goes into polls and what becomes the plan.
module Guests
  class ActivitiesController < ApplicationController
    include GuestAccess

    skip_before_action :authenticate_user!
    before_action :set_guest_participant

    def create
      activity = @event.activities.build(activity_params.merge(source: :guest, suggested_by: @participant))

      if activity.save
        redirect_to guests_event_participant_path(@event), status: :see_other,
                                                           notice: "Thanks! #{activity.title} was added to the ideas."
      else
        redirect_to guests_event_participant_path(@event), status: :see_other,
                                                           alert: activity.errors.full_messages.to_sentence
      end
    end

    private

    def activity_params
      params.require(:activity).permit(:title, :location, :price, :category)
    end
  end
end
