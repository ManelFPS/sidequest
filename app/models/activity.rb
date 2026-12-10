class Activity < ApplicationRecord
  belongs_to :event

  # Deleting an activity removes it from any poll (and the votes for it).
  has_many :poll_options, dependent: :destroy

  enum :source, {
    manual: 0,
    ai: 1
  }, validate: true

  validates :title, presence: true
  validates :price,
            numericality: { greater_than_or_equal_to: 0, less_than: 100_000 },
            allow_nil: true

  scope :published, -> { where(published: true) }
end
