# One ranked option on a ballot (rank 1 = favourite).
class PollChoice < ApplicationRecord
  belongs_to :poll_response, inverse_of: :poll_choices
  belongs_to :poll_option

  validates :rank, numericality: { only_integer: true, greater_than: 0 }
  validate :option_belongs_to_poll

  private

  def option_belongs_to_poll
    return if poll_response.nil? || poll_option.nil?
    return if poll_option.poll_id == poll_response.poll_id

    errors.add(:poll_option, "must belong to this poll")
  end
end
