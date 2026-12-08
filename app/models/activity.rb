class Activity < ApplicationRecord
  belongs_to :event

  enum :source, {
    manual: 0,
    ai: 1
  }, validate: true

  validates :title, presence: true

  scope :published, -> { where(published: true) }
end
