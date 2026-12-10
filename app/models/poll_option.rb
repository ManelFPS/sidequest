class PollOption < ApplicationRecord
  belongs_to :poll
  belongs_to :activity, optional: true

  has_many :poll_choices, dependent: :destroy

  validates :activity_id, uniqueness: { scope: :poll_id }, allow_nil: true
  validates :starts_at, uniqueness: { scope: :poll_id }, allow_nil: true
  validate :valid_activity_option, if: -> { poll&.activities? }
  validate :valid_date_option, if: -> { poll&.dates? }

  def label
    activity ? activity.title : starts_at.strftime("%a %d %b %Y, %H:%M")
  end

  private

  def valid_activity_option
    errors.add(:starts_at, "must be blank in an activities poll") if starts_at.present?

    if activity.nil?
      errors.add(:activity, "must be chosen")
    elsif activity.event_id != poll.event_id
      errors.add(:activity, "must belong to this event")
    elsif !activity.published?
      errors.add(:activity, "must be published")
    end
  end

  def valid_date_option
    errors.add(:activity, "must be blank in a dates poll") if activity_id.present?

    event = poll.event
    if starts_at.blank?
      errors.add(:starts_at, "can't be blank")
    elsif !starts_at.to_date.between?(event.earliest_date, event.latest_date)
      errors.add(:starts_at, "must be within the planning period")
    end
  end
end
