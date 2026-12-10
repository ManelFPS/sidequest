class Availability < ApplicationRecord
  belongs_to :participant, inverse_of: :availabilities

  validates :available_on, presence: true, uniqueness: { scope: :participant_id }
  # Only checked when the date changes, so a saved date that's now in the past never blocks saving.
  validate :within_planning_window, if: :will_save_change_to_available_on?

  private

  def within_planning_window
    return if available_on.blank? || participant.nil?

    window = participant.event.selectable_dates
    return if window.cover?(available_on)

    from, to = [window.first, window.last].map { |date| date.strftime("%d %b %Y") }
    errors.add(:available_on, "must be between #{from} and #{to}")
  end
end
