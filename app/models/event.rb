class Event < ApplicationRecord
  belongs_to :group

  has_one :organizer, through: :group, source: :user

  has_many :participants
  has_many :availabilities, through: :participants
  has_many :activities

  has_one :ai_chat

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
  validate :valid_date_range

  private

  def valid_date_range
    return if earliest_date.blank? || latest_date.blank?
    return if latest_date >= earliest_date

    errors.add(:latest_date, "must be on or after the earliest date")
  end
end
