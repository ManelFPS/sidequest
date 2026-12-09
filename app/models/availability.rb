class Availability < ApplicationRecord
  # How far ahead participants can pick dates.
  BOOKING_WINDOW = 3.months

  belongs_to :participant, inverse_of: :availabilities

  validates :available_on, presence: true, uniqueness: { scope: :participant_id }
  validate :within_booking_window, if: :will_save_change_to_available_on?

  # Dates a participant can choose from: today up to 3 months ahead.
  def self.selectable_dates
    Date.current..(Date.current + BOOKING_WINDOW)
  end

  private

  def within_booking_window
    return if available_on.blank? || self.class.selectable_dates.cover?(available_on)

    window = self.class.selectable_dates
    from, to = [window.first, window.last].map { |date| date.strftime("%d %b %Y") }
    errors.add(:available_on, "must be between #{from} and #{to}")
  end
end
