# Organizer side: the event's organizer adds participants and manages their invite links.
class ParticipantsController < ApplicationController
  before_action :set_event
  # Invite links can still be regenerated or revoked after finalizing,
  # so guests can be given (or denied) access to the final plan.
  before_action :ensure_event_open, only: %i[create edit update destroy]
  before_action :set_participant, only: %i[edit update destroy regenerate_access revoke_access]

  def create
    @participant = @event.participants.build(participant_params)

    if @participant.save
      redirect_to @event,
                  notice: "#{@participant.name} added. Invite link: #{guest_invitation_url(token: @participant.token)}"
    else
      redirect_to @event, alert: @participant.errors.full_messages.to_sentence
    end
  end

  def edit
    @participant.availabilities.build if @participant.availabilities.empty?
  end

  def update
    if @participant.update(participant_params)
      redirect_to @event, notice: "Participant updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @participant.destroy
    redirect_to @event, status: :see_other, notice: "Participant removed."
  end

  def regenerate_access
    @participant.regenerate_access!
    redirect_to @event,
                notice: "New invite link for #{@participant.name}: #{guest_invitation_url(token: @participant.token)}"
  end

  def revoke_access
    @participant.revoke_access!
    redirect_to @event, notice: "#{@participant.name}'s invite link has been revoked."
  end

  private

  # Only the organizer (owner of the event's group) can manage its participants.
  def set_event
    @event = current_user.events.find(params[:event_id])
  end

  def ensure_event_open
    return unless @event.final_plan?

    redirect_to event_path(@event),
                alert: "This event has already been finalized.",
                status: :see_other
  end

  def set_participant
    @participant = @event.participants.find(params[:id])
  end

  def participant_params
    params.require(:participant).permit(
      :name,
      :preferences,
      :budget,
      :preferred_location,
      availabilities_attributes: %i[id available_on _destroy]
    )
  end
end
