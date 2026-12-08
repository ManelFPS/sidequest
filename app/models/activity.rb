class Activity < ApplicationRecord
  belongs_to :event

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
