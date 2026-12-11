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

  after_create_commit :broadcast_to_event_page

  private

  def broadcast_to_event_page
    broadcast_remove_to event, target: "activities_empty"
    broadcast_prepend_to event,
                         target: "activities",
                         partial: "activities/activity_column",
                         locals: { activity: self }

    # The SideKick chat page listens to the chat's stream, not the event's:
    # refresh its "Activities" card too, so ideas SideKick adds show up straight away.
    return unless event.ai_chat

    broadcast_replace_to event.ai_chat,
                         target: "sidekick_activities",
                         partial: "ai_chats/activities_card",
                         locals: { event: event }
  end
end
