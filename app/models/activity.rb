class Activity < ApplicationRecord
  # Each category has a label (for the form) and a drawing (ActivitiesHelper#activity_image_tag).
  # Most drawings are shared with the group pictures; "other" is the fallback.
  CATEGORIES = {
    "outdoors" => { label: "Outdoors & nature", picture: "groups/mountains.svg" },
    "beach" => { label: "Beach & water", picture: "groups/beach.svg" },
    "food" => { label: "Food & dinner", picture: "groups/dinner.svg" },
    "drinks" => { label: "Drinks & café", picture: "activities/drinks.svg" },
    "culture" => { label: "Museum & culture", picture: "activities/culture.svg" },
    "cinema" => { label: "Cinema & theatre", picture: "activities/cinema.svg" },
    "music" => { label: "Music & concerts", picture: "groups/music.svg" },
    "games" => { label: "Games", picture: "groups/games.svg" },
    "sports" => { label: "Sports", picture: "groups/sports.svg" },
    "workshop" => { label: "Workshop & class", picture: "activities/workshop.svg" },
    "city" => { label: "City & sightseeing", picture: "groups/city.svg" },
    "party" => { label: "Party", picture: "groups/birthday.svg" },
    "camping" => { label: "Camping", picture: "groups/campfire.svg" },
    "winter" => { label: "Snow & winter", picture: "groups/winter.svg" },
    "trip" => { label: "Day trip", picture: "groups/travel.svg" },
    "other" => { label: "Other", picture: "groups/friends.svg" }
  }.freeze

  belongs_to :event

  # Deleting an activity removes it from any poll (and the votes for it).
  has_many :poll_options, dependent: :destroy

  enum :source, {
    manual: 0,
    ai: 1
  }, validate: true

  validates :title, presence: true
  validates :category, inclusion: { in: CATEGORIES.keys }
  validates :price,
            numericality: { greater_than_or_equal_to: 0, less_than: 100_000 },
            allow_nil: true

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
