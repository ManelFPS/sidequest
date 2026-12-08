class Availability < ApplicationRecord
  belongs_to :participant, inverse_of: :availabilities

  validates :available_on, presence: true, uniqueness: { scope: :participant_id }
  validate :within_event_dates

  private

  def within_event_dates
    event = participant&.event
    return if available_on.blank? || event.nil? || event.earliest_date.blank? || event.latest_date.blank?
    return if available_on.between?(event.earliest_date, event.latest_date)

    from, to = [event.earliest_date, event.latest_date].map { |date| date.strftime("%d %b %Y") }
    errors.add(:available_on, "must be between #{from} and #{to}")
  end
end
