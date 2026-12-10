# Guest side: the invited participant fills in preferences, budget and available dates.
module Guests
  class ParticipantsController < ApplicationController
    include GuestAccess

    skip_before_action :authenticate_user!
    before_action :set_guest_participant
    before_action :ensure_responses_open, only: %i[edit update]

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

    private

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
