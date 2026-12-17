# Guest side: the invited participant fills in preferences, budget and available dates,
# and once the plan is final replies Going / Maybe / Can't make it (RSVP).
module Guests
  class ParticipantsController < ApplicationController
    include GuestAccess

    skip_before_action :authenticate_user!
    before_action :set_guest_participant
    before_action :ensure_responses_open, only: %i[edit update]
    before_action :ensure_plan_final, only: :rsvp
    before_action :ensure_completed, only: :rate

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
        # Straight on to the first poll still to vote on, if there is one.
        if (poll = @participant.next_poll_to_vote)
          redirect_to new_guests_event_poll_response_path(@event, poll),
                      notice: "Saved! Now rank the options.", status: :see_other
        else
          redirect_to guests_event_participant_path(@event), notice: "Your availability and preferences have been saved!"
        end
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

    # "How was it?" once the event has happened; anonymous, and can be changed.
    def rate
      if @participant.update(rating_params)
        redirect_to guests_event_participant_path(@event), notice: "Thanks for rating!", status: :see_other
      else
        redirect_to guests_event_participant_path(@event),
                    alert: @participant.errors.full_messages.to_sentence, status: :see_other
      end
    end

    private

    def ensure_completed
      return if @event.completed?

      redirect_to guests_event_participant_path(@event),
                  alert: "You can rate it once the quest has happened.", status: :see_other
    end

    def rating_params
      params.require(:participant).permit(:rating, :rating_comment)
    end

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
