class Participant < ApplicationRecord
  belongs_to :event
  belongs_to :user, optional: true

  has_many :availabilities, dependent: :destroy

  validates :name, presence: true
  validates :user_id, uniqueness: { scope: :event_id }, allow_nil: true
end
