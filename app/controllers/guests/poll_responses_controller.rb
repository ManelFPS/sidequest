# Guest side: an invited participant ranks a poll's options (or picks "None of the above").
module Guests
  class PollResponsesController < ApplicationController
    include GuestAccess

    skip_before_action :authenticate_user!
    before_action :set_guest_participant
    before_action :set_poll
    before_action :ensure_voting_open
    before_action :set_response

    def new
      build_choice_rows
      render :edit
    end

    def create
      save_response
    end

    def edit
      build_choice_rows
    end

    def update
      save_response
    end

    private

    def save_response
      if @response.update(response_params)
        # Next poll still to vote on, or back to their page when everything is done.
        if (next_poll = @participant.next_poll_to_vote)
          redirect_to new_guests_event_poll_response_path(@event, next_poll),
                      notice: "Vote saved. One more poll to go.", status: :see_other
        else
          redirect_to guests_event_participant_path(@event), status: :see_other,
                      notice: "All done ✓ You can change your answers until the plan is final."
        end
      else
        build_choice_rows
        render :edit, status: :unprocessable_entity
      end
    end

    # The poll is looked up through the guest's own event, so another event's poll is a 404.
    def set_poll
      @poll = @event.polls.find(params[:poll_id])
    end

    def set_response
      @response = @poll.response_for(@participant) || @poll.poll_responses.build(participant: @participant)
    end

    # One row per option, in a stable order: the saved choice if there is one, otherwise a blank one.
    def build_choice_rows
      options = @poll.poll_options.includes(:activity).order(:starts_at, :id)
      @rows = options.map do |option|
        @response.poll_choices.find { |choice| choice.poll_option_id == option.id } ||
          @response.poll_choices.build(poll_option: option)
      end
    end

    def ensure_voting_open
      return if @poll.open?

      redirect_to guests_event_participant_path(@event),
                  alert: "The plan is final, so voting is closed.",
                  status: :see_other
    end

    def response_params
      permitted = params.require(:poll_response).permit(
        :none_of_the_above,
        poll_choices_attributes: %i[id poll_option_id rank]
      )

      # A saved choice that was tapped off arrives with a blank rank. reject_if would
      # just skip it, so mark it for deletion instead.
      permitted[:poll_choices_attributes]&.each_value do |attributes|
        attributes[:_destroy] = "1" if attributes[:id].present? && attributes[:rank].blank?
      end

      permitted
    end
  end
end
