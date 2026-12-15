# Shared by the guest controllers: finds the invited participant from the session token.
module GuestAccess
  extend ActiveSupport::Concern

  private

  # The participant comes from the token in the session, never from the URL,
  # so a guest can only ever see and edit their own entry.
  def set_guest_participant
    token = session[:guest_participant_token]
    @participant = Participant.find_by(token: token, event_id: params[:event_id]) if token.present?

    if @participant.nil? || @participant.access_revoked?
      session.delete(:guest_participant_token) if @participant&.access_revoked?
      redirect_to root_path, alert: "Please open your personal invitation link to continue."
    else
      @event = @participant.event
      @event.complete_if_past!
    end
  end
end
