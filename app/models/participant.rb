class Participant < ApplicationRecord
  # Secure random invite token (SecureRandom.base58, 24 chars), generated on create.
  # Call `regenerate_token` to invalidate an old invite link.
  has_secure_token :token, length: 24

  belongs_to :event
  # Live refresh (Event#live_stream): the open dashboard and guest pages reload themselves. Answers, RSVP, ratings.
  after_commit -> { event&.refresh_live_pages }
  belongs_to :user, optional: true

  has_many :availabilities, -> { order(:available_on) }, dependent: :destroy, inverse_of: :participant
  accepts_nested_attributes_for :availabilities, allow_destroy: true, reject_if: :all_blank

  has_many :poll_responses, dependent: :destroy
  # Their ideas stay when they're removed (the database clears suggested_by_id).
  has_many :suggested_activities, class_name: "Activity", foreign_key: :suggested_by_id,
                                  inverse_of: :suggested_by, dependent: nil

  validates :name, presence: true
  validates :user_id, uniqueness: { scope: :event_id }, allow_nil: true
  validates :budget, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validate :availability_dates_are_unique
  validate :rsvp_only_once_the_plan_is_final, if: :rsvp_changed?
  # "How was it?": anonymous (only the score and comment are ever shown), once the event is completed.
  validates :rating, numericality: { only_integer: true, in: 1..5 }, allow_nil: true
  validates :rating_comment, length: { maximum: 500 }
  validate :rating_only_once_completed, if: -> { rating_changed? || rating_comment_changed? }

  # The reply to the final plan; nil = no reply yet. Anyone can reply (whatever dates
  # they gave) and change it any time while the event is finalized.
  enum :rsvp, { going: 0, maybe: 1, not_going: 2 }, prefix: true, validate: { allow_nil: true }

  scope :active, -> { where(access_revoked_at: nil) }
  scope :submitted, -> { where.not(submitted_at: nil) }

  def access_revoked?
    access_revoked_at.present?
  end

  def submitted?
    submitted_at.present?
  end

  # The guest pages walk through what's left to do: after saving the form or a vote,
  # the next stop is the oldest poll without this person's vote (nil = all done).
  def next_poll_to_vote
    return if event.final_plan?

    event.polls.where.not(id: poll_responses.select(:poll_id)).order(:created_at).first
  end

  # Uses the loaded availabilities, so preload them when calling this for many participants.
  def free_on?(date)
    availabilities.any? { |availability| availability.available_on == date }
  end

  # The availability calendar sends the picked days as one string: "2027-01-11, 2027-01-15".
  # Unpicked saved days are deleted and new ones added when the participant is saved,
  # so the usual Availability validations (planning window, duplicates) still apply.
  def available_dates=(value)
    dates = value.to_s.split(",").filter_map { |text| parse_date(text.strip) }.uniq

    availabilities.each do |availability|
      availability.mark_for_destruction unless dates.include?(availability.available_on)
    end

    existing = availabilities.map(&:available_on)
    (dates - existing).each { |date| availabilities.build(available_on: date) }
  end

  def available_dates
    availabilities.reject(&:marked_for_destruction?).filter_map { |a| a.available_on&.iso8601 }.join(", ")
  end

  def revoke_access!
    update!(access_revoked_at: Time.current)
  end

  # New token = old invite link stops working; also restores revoked access.
  def regenerate_access!
    transaction do
      regenerate_token
      update!(access_revoked_at: nil, access_version: access_version + 1)
    end
  end

  private

  def parse_date(text)
    Date.iso8601(text)
  rescue Date::Error
    nil
  end

  def rsvp_only_once_the_plan_is_final
    errors.add(:rsvp, "can only be given once the plan is final") unless event&.finalized?
  end

  def rating_only_once_completed
    if !event&.completed?
      errors.add(:rating, "can only be given once the quest has happened")
    elsif rsvp_not_going?
      errors.add(:rating, "is only for people who went")
    end
  end

  # The uniqueness validation on Availability can't see other unsaved rows
  # in the same form, so catch duplicate dates here instead of hitting the DB index.
  def availability_dates_are_unique
    dates = availabilities.reject(&:marked_for_destruction?).filter_map(&:available_on)
    return if dates.uniq.size == dates.size

    errors.add(:base, "You picked the same date more than once")
  end
end
