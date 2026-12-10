class Participant < ApplicationRecord
  # Secure random invite token (SecureRandom.base58, 24 chars), generated on create.
  # Call `regenerate_token` to invalidate an old invite link.
  has_secure_token :token, length: 24

  belongs_to :event
  belongs_to :user, optional: true

  has_many :availabilities, -> { order(:available_on) }, dependent: :destroy, inverse_of: :participant
  accepts_nested_attributes_for :availabilities, allow_destroy: true, reject_if: :all_blank

  has_many :poll_responses, dependent: :destroy

  validates :name, presence: true
  validates :user_id, uniqueness: { scope: :event_id }, allow_nil: true
  validates :budget, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validate :availability_dates_are_unique

  scope :active, -> { where(access_revoked_at: nil) }
  scope :submitted, -> { where.not(submitted_at: nil) }

  def access_revoked?
    access_revoked_at.present?
  end

  def submitted?
    submitted_at.present?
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

  # The uniqueness validation on Availability can't see other unsaved rows
  # in the same form, so catch duplicate dates here instead of hitting the DB index.
  def availability_dates_are_unique
    dates = availabilities.reject(&:marked_for_destruction?).filter_map(&:available_on)
    return if dates.uniq.size == dates.size

    errors.add(:base, "You picked the same date more than once")
  end
end
