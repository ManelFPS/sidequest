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

  after_create_commit :broadcast_to_event_page
  after_destroy_commit :broadcast_removal
  after_update_commit :broadcast_activities_card

  private

  def broadcast_to_event_page
    broadcast_remove_to event, target: "activities_empty"
    broadcast_prepend_to event,
                         target: "activities",
                         partial: "activities/activity_column",
                         locals: { activity: self }
    broadcast_activities_card
  end

  def broadcast_removal
    broadcast_remove_to event, target: "column_activity_#{id}"   # card on the event page
    broadcast_activities_card                                    # side panel in the chat
  end

  # Re-renders the whole "Activities" card in the chat's side panel (list + count)
  def broadcast_activities_card
    broadcast_replace_to event,
                         target: "sidekick_activities",
                         partial: "ai_chats/activities_card",
                         locals: { event: event }
  end
end
