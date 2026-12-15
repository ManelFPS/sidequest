# Organizer side: the event's organizer adds participants and manages their invite links.
class ParticipantsController < ApplicationController
  before_action :set_event
  # Invite links can still be regenerated or revoked after finalizing,
  # so guests can be given (or denied) access to the final plan.
  before_action :ensure_event_open, only: %i[create copy edit update destroy]
  before_action :set_participant, only: %i[edit update destroy regenerate_access revoke_access]

  def create
    @participant = @event.participants.build(participant_params)

    if @participant.save
      redirect_to @event,
                  notice: "#{@participant.name} added. Copy their invite link below."
    else
      redirect_to @event, alert: @participant.errors.full_messages.to_sentence
    end
  end

  # Reuse the guest list of another event in the same group (names only, new links).
  def copy
    source = @event.group.events.where.not(id: @event.id).find(params[:from_event_id])
    copied = @event.copy_guests_from(source)

    if copied.any?
      redirect_to @event, status: :see_other,
                          notice: "Added #{copied.map(&:name).to_sentence} from #{source.name}. " \
                                  "Send them their links below."
    else
      redirect_to @event, status: :see_other, notice: "Everyone from #{source.name} is already here."
    end
  end

  def edit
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
                notice: "New invite link for #{@participant.name} is ready. Copy it below."
  end

  def revoke_access
    @participant.revoke_access!
    redirect_to @event, notice: "#{@participant.name}'s invite link has been revoked."
  end

  # The organizer joins their own event as a participant (created on first click),
  # then fills in dates and votes on the same pages guests use. Once the plan is final
  # it only lets an organizer who already joined in reply (RSVP); it never adds them then.
  def join
    participant = @event.participants.find_by(user: current_user)

    if participant.nil?
      if @event.final_plan?
        return redirect_to event_path(@event), status: :see_other,
                                               alert: "You didn't join this event before it was finalized."
      end

      participant = @event.participants.create!(
        user: current_user, name: current_user.name.presence || current_user.email.split("@").first
      )
    end
    participant.regenerate_access! if participant.access_revoked?

    # Same as opening the personal invite link (Guests::SessionsController#create).
    session[:guest_participant_token] = participant.token

    if participant.submitted? || @event.final_plan?
      redirect_to guests_event_participant_path(@event)
    else
      redirect_to edit_guests_event_participant_path(@event),
                  notice: "Add your own dates and preferences, then vote in the polls."
    end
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
      :available_dates
    )
  end
end
