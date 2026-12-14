# Guest side: the invited participant fills in preferences, budget and available dates,
# and once the plan is final replies Going / Maybe / Can't make it (RSVP).
module Guests
  class ParticipantsController < ApplicationController
    include GuestAccess

    skip_before_action :authenticate_user!
    before_action :set_guest_participant
    before_action :ensure_responses_open, only: %i[edit update]
    before_action :ensure_plan_final, only: :rsvp

    RSVP_THANKS = {
      "going" => "Thanks! You're going.",
      "maybe" => "Thanks! You might come.",
      "not_going" => "Thanks! You can't make it."
    }.freeze

    def show
    end

    def edit
    end

    def update
      if @participant.update(guest_participant_params.merge(submitted_at: Time.current))
        redirect_to guests_event_participant_path(@event), notice: "Your availability and preferences have been saved!"
      else
        render :edit, status: :unprocessable_entity
      end
    end

    # Anyone can reply, whatever dates they gave, and change it any time while finalized.
    def rsvp
      answer = params[:rsvp].to_s

      if RSVP_THANKS.key?(answer) && @participant.update(rsvp: answer)
        redirect_to guests_event_participant_path(@event), notice: RSVP_THANKS[answer], status: :see_other
      else
        redirect_to guests_event_participant_path(@event),
                    alert: "Your reply couldn't be saved. Please try again.", status: :see_other
      end
    end

    private

    def ensure_plan_final
      return if @event.finalized?

      redirect_to guests_event_participant_path(@event),
                  alert: "You can reply once the plan is final.", status: :see_other
    end

    def ensure_responses_open
      return unless @event.final_plan?

      redirect_to guests_event_participant_path(@event),
                  alert: "The plan is final, so responses are closed.",
                  status: :see_other
    end

    def guest_participant_params
      params.require(:participant).permit(
        :name,
        :preferences,
        :budget,
        :preferred_location,
        :available_dates
      )
    end
  end
end
