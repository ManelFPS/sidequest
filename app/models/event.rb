class Event < ApplicationRecord
  belongs_to :group

  has_one :organizer, through: :group, source: :user

  # A finalized event points at its chosen activity: clear that first, or the
  # database refuses to delete the activities below. prepend: true makes it run
  # before the dependent: :destroy callbacks, which run in declaration order.
  before_destroy -> { update_column(:selected_activity_id, nil) }, prepend: true

  has_many :participants, dependent: :destroy
  has_many :availabilities, through: :participants
  has_many :activities, dependent: :destroy
  has_many :polls, dependent: :destroy

  has_one :ai_chat, dependent: :destroy

  belongs_to :selected_activity,
             class_name: "Activity",
             optional: true

  enum :status, {
    collecting: 0,
    planning: 1,
    finalized: 2,
    completed: 3
  }, validate: true

  validates :name, :earliest_date, :latest_date, presence: true

  validates :selected_activity_id, :scheduled_at,
            presence: true,
            if: :final_plan?

  validate :valid_date_range
  validate :valid_selected_activity, if: :final_plan?
  validate :scheduled_date_within_range, if: :final_plan?

  def final_plan?
    finalized? || completed?
  end

  # Days participants (and date polls) can choose: the planning window, never in the past.
  # Empty once the window is over.
  def selectable_dates
    [earliest_date, Date.current].max..latest_date
  end

  # How many active participants said they're free on each day: { date => count }.
  def free_counts
    availabilities.merge(Participant.active).group(:available_on).count
  end

  # Who can make the scheduled date, based on the dates participants gave.
  # There is no RSVP yet, so this is "said they're free that day", not "confirmed".
  # Returns { available: [...], unavailable: [...], no_response: [...] }.
  def attendance
    date = scheduled_at&.to_date
    groups = { available: [], unavailable: [], no_response: [] }

    participants.active.includes(:availabilities).order(:name).each do |participant|
      dates = participant.availabilities.map(&:available_on)

      if dates.include?(date)
        groups[:available] << participant
      elsif participant.submitted? || dates.any?
        groups[:unavailable] << participant
      else
        groups[:no_response] << participant
      end
    end

    groups
  end

  private

  def valid_date_range
    return if earliest_date.blank? || latest_date.blank?
    return if latest_date >= earliest_date

    errors.add(:latest_date, "must be on or after the earliest date")
  end

  def valid_selected_activity
    return if selected_activity_id.blank?

    if selected_activity.nil? || selected_activity.event_id != id
      errors.add(:selected_activity_id, "must belong to this event")
    elsif !selected_activity.published?
      errors.add(:selected_activity_id, "must be published")
    end
  end

  def scheduled_date_within_range
    return if scheduled_at.blank?
    return if earliest_date.blank? || latest_date.blank?
    return if scheduled_at.to_date.between?(earliest_date, latest_date)

    errors.add(:scheduled_at, "must be within the planning period")
  end
end
