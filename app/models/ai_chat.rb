class AiChat < ApplicationRecord
  belongs_to :event

  has_many :ai_messages, dependent: :destroy

  validates :event_id, uniqueness: true
end
