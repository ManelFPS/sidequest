class Poll < ApplicationRecord
  belongs_to :event
  # Live refresh (Event#live_stream): the open dashboard and guest pages reload themselves. New or deleted polls.
  after_commit -> { event&.refresh_live_pages }

  has_many :poll_options, dependent: :destroy
  has_many :poll_responses, dependent: :destroy

  # What participants vote on: the event's activity ideas, or dates/times.
  enum :kind, {
    activities: 0,
    dates: 1
  }, validate: true

  validates :question, presence: true
  # Only on create: deleting an activity later may leave fewer options, and that's fine.
  validate :at_least_two_options, on: :create

  # Voting closes once the event has a final plan.
  def open?
    !event.final_plan?
  end

  def response_for(participant)
    poll_responses.find_by(participant: participant)
  end

  def none_of_the_above_count
    poll_responses.where(none_of_the_above: true).count
  end

  # Ranked results. With N options, a 1st choice is worth N points, a 2nd N - 1, and so on.
  # Returns [{ option:, points:, first_choices: }, ...], best first.
  def results
    options = poll_options.includes(:activity, :poll_choices).to_a
    size = options.size

    rows = options.map do |option|
      ranks = option.poll_choices.map(&:rank)
      {
        option: option,
        points: ranks.sum { |rank| [size - rank + 1, 0].max },
        first_choices: ranks.count(1)
      }
    end

    rows.sort_by { |row| [-row[:points], -row[:first_choices], row[:option].id] }
  end

  private

  def at_least_two_options
    return if poll_options.reject(&:marked_for_destruction?).size >= 2

    errors.add(:base, "Add at least two options")
  end
end
