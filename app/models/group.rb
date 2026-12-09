class Group < ApplicationRecord
  belongs_to :user

  has_many :events

  validates :name, presence: true, uniqueness: { scope: :user_id }
end
