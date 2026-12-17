# One participant's ballot for one poll: ranked choices, or "None of the above".
class PollResponse < ApplicationRecord
  belongs_to :poll
  belongs_to :participant
  # Live refresh (Event#live_stream): the open dashboard and guest pages reload themselves. Votes.
  after_commit -> { poll&.event&.refresh_live_pages }

  has_many :poll_choices, -> { order(:rank) }, dependent: :destroy, inverse_of: :poll_response
  # The voting form will send one row per option; a blank rank means "not ranked".
  accepts_nested_attributes_for :poll_choices,
                                allow_destroy: true,
                                reject_if: ->(attributes) { attributes["rank"].blank? }

  validates :participant_id, uniqueness: { scope: :poll_id }
  validate :poll_is_open
  validate :participant_can_vote
  validate :choices_or_none_of_the_above
  validate :ranks_are_consecutive
  validate :options_are_unique

  private

  # Finalized events are only locked in controllers elsewhere; votes are locked here too.
  def poll_is_open
    return if poll.nil? || poll.open?

    errors.add(:base, "Voting is closed for this quest")
  end

  def participant_can_vote
    return if poll.nil? || participant.nil?

    if participant.event_id != poll.event_id
      errors.add(:participant, "isn't invited to this quest")
    elsif participant.access_revoked?
      errors.add(:participant, "no longer has access to this quest")
    end
  end

  def choices_or_none_of_the_above
    if none_of_the_above? && current_choices.any?
      errors.add(:base, "Rank options or choose \"None of the above\", not both")
    elsif !none_of_the_above? && current_choices.empty?
      errors.add(:base, "Rank at least one option or choose \"None of the above\"")
    end
  end

  # Ranks must be 1, 2, 3... with no gaps or repeats. Checked in memory,
  # because the database can't see unsaved rows from the same form.
  def ranks_are_consecutive
    ranks = current_choices.map(&:rank).compact
    return if ranks.empty? || ranks.sort == (1..ranks.size).to_a

    errors.add(:base, "Rankings must go 1st, 2nd, 3rd... without gaps or repeats")
  end

  def options_are_unique
    option_ids = current_choices.map(&:poll_option_id).compact
    return if option_ids.uniq.size == option_ids.size

    errors.add(:base, "You picked the same option more than once")
  end

  def current_choices
    poll_choices.reject(&:marked_for_destruction?)
  end
end
