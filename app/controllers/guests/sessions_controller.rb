# Guest side: a participant opens their personal invite link (/invite/:token).
# No account needed — the secure token is their key.
module Guests
  class SessionsController < ApplicationController
    skip_before_action :authenticate_user!
    before_action :set_participant_by_token, only: %i[show create]

    def show
    end

    def create
      session[:guest_participant_token] = @participant.token
      redirect_to edit_guests_event_participant_path(@event),
                  notice: "Welcome, #{@participant.name}! Please enter your preferences and availability."
    end

    def destroy
      session.delete(:guest_participant_token)
      redirect_to root_path, notice: "Guest session ended."
    end

    private

    def set_participant_by_token
      @participant = Participant.find_by(token: params[:token].to_s)

      if @participant.nil? || @participant.access_revoked?
        redirect_to root_path, alert: "This invitation link is invalid or has been revoked."
      else
        @event = @participant.event
      end
    end
  end
end
