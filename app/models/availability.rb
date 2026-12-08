class Availability < ApplicationRecord
  belongs_to :participant

  validates :available_on, presence: true
  validates :available_on, uniqueness: { scope: :participant_id }
end
