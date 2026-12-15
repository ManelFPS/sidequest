# Guest side: a participant opens their personal invite link (/invite/:token).
# No account needed — the secure token is their key.
module Guests
  class SessionsController < ApplicationController
    skip_before_action :authenticate_user!
    before_action :set_participant_by_token, only: %i[show create]

    def show
      # Already signed in with this link in this browser: skip the invite page.
      # Nothing new is stored, so this GET stays free of side effects.
      redirect_to_guest_page if session[:guest_participant_token] == @participant.token
    end

    def create
      session[:guest_participant_token] = @participant.token
      redirect_to_guest_page
    end

    def destroy
      session.delete(:guest_participant_token)
      redirect_to root_path, notice: "Guest session ended."
    end

    private

    # Once the plan is final, responses are closed: go to the guest's own page instead.
    # Guests who already responded also land there, with an "Edit" button.
    def redirect_to_guest_page
      if @event.final_plan?
        redirect_to guests_event_participant_path(@event)
      elsif @participant.submitted?
        redirect_to guests_event_participant_path(@event), notice: "Welcome back, #{@participant.name}!"
      else
        redirect_to edit_guests_event_participant_path(@event),
                    notice: "Welcome, #{@participant.name}! Please enter your preferences and availability."
      end
    end

    def set_participant_by_token
      @participant = Participant.find_by(token: params[:token].to_s)

      if @participant.nil? || @participant.access_revoked?
        redirect_to root_path, alert: "This invitation link is invalid or has been revoked."
      else
        @event = @participant.event
        @event.complete_if_past!
      end
    end
  end
end
