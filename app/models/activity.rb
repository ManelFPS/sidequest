class Activity < ApplicationRecord
  # Each category has a label (for the form), a drawing (ActivitiesHelper#activity_image_tag)
  # and a hint telling SideKick what belongs in it (Activity.category_guide).
  # Most drawings are shared with the group pictures; "other" is the fallback.
  CATEGORIES = {
    "outdoors" => { label: "Outdoors & nature", picture: "groups/mountains.svg",
                    hint: "hiking, picnics, parks, gardens, nature walks, cycling" },
    "beach" => { label: "Beach & water", picture: "groups/beach.svg",
                 hint: "beach days, swimming, surfing, kayaking, boat trips" },
    "food" => { label: "Food & dinner", picture: "groups/dinner.svg",
                hint: "restaurants, dinners, brunch, food markets, food tours" },
    "drinks" => { label: "Drinks & café", picture: "activities/drinks.svg",
                  hint: "bars, pubs, wine or beer tasting, cafés, rooftop drinks" },
    "culture" => { label: "Museum & culture", picture: "activities/culture.svg",
                   hint: "museums, galleries, exhibitions, monuments, historic sites" },
    "cinema" => { label: "Cinema & theatre", picture: "activities/cinema.svg",
                  hint: "films, theatre, stand-up comedy, shows" },
    "music" => { label: "Music & concerts", picture: "groups/music.svg",
                 hint: "concerts, karaoke, live music, festivals, DJ sets" },
    "games" => { label: "Games", picture: "groups/games.svg",
                 hint: "board games, trivia or quiz nights, escape rooms, bowling, arcades, video games" },
    "sports" => { label: "Sports", picture: "groups/sports.svg",
                  hint: "football, padel, climbing, running, gym classes, watching a match" },
    "workshop" => { label: "Workshop & class", picture: "activities/workshop.svg",
                    hint: "cooking classes, pottery, painting, crafts, any hands-on class" },
    "city" => { label: "City & sightseeing", picture: "groups/city.svg",
                hint: "city walks, sightseeing, guided tours, shopping, viewpoints" },
    "party" => { label: "Party", picture: "groups/birthday.svg",
                 hint: "birthdays, house parties, nightclubs, dancing" },
    "camping" => { label: "Camping", picture: "groups/campfire.svg",
                   hint: "camping, campfires, overnight trips in nature" },
    "winter" => { label: "Snow & winter", picture: "groups/winter.svg",
                  hint: "skiing, snowboarding, ice skating, snow trips" },
    "trip" => { label: "Day trip", picture: "groups/travel.svg",
                hint: "day trips or weekends to another town, road trips" },
    "other" => { label: "Other", picture: "groups/friends.svg",
                 hint: "anything that fits none of the above" }
  }.freeze

  # For SideKick's tools: one line per category, e.g. "music: concerts, karaoke, …".
  def self.category_guide
    CATEGORIES.map { |key, category| "#{key}: #{category[:hint]}" }.join("\n")
  end

  # SideKick's tools take free text: anything that isn't one of our categories becomes "other".
  def self.category_for(value)
    key = value.to_s.strip.downcase
    CATEGORIES.key?(key) ? key : "other"
  end

  belongs_to :event
  # Ideas guests add from their invite page (Guests::ActivitiesController).
  belongs_to :suggested_by, class_name: "Participant", optional: true

  GUEST_SUGGESTION_LIMIT = 5 # per guest and event

  # Deleting an activity removes it from any poll (and the votes for it).
  has_many :poll_options, dependent: :destroy

  enum :source, {
    manual: 0,
    ai: 1,
    guest: 2
  }, validate: true

  validates :title, presence: true
  validates :category, inclusion: { in: CATEGORIES.keys }
  validates :price,
            numericality: { greater_than_or_equal_to: 0, less_than: 100_000 },
            allow_nil: true

  # Optional booking or ticket page, pasted by the organizer (never made up by SideKick).
  # "bowling.pt/book" gets https://; only http(s) links with a host, since guests click it too.
  normalizes :booking_url, with: lambda { |url|
    url = url.strip
    next if url.blank?

    url.match?(/\A[a-z][a-z0-9+.-]*:/i) ? url : "https://#{url}" # keeps any scheme, so bad ones fail below
  }
  validates :booking_url, length: { maximum: 500 }, allow_nil: true
  validate :guest_suggestion_allowed, on: :create, if: :guest?
  validate :booking_url_is_a_web_link, if: -> { booking_url.present? }

  after_create_commit :broadcast_to_event_page
  after_commit :look_up_place_later, on: %i[create update], if: :place_query_changed?
  after_destroy_commit :broadcast_removal
  after_update_commit :broadcast_activities_card

  private

  # Real photos (GooglePlaces): look the place up again when its name or location changes.
  # Without a location a bare "Picnic" could match anywhere, so it keeps the drawing.
  def place_query_changed?
    GooglePlaces.enabled? && (saved_change_to_title? || saved_change_to_location?)
  end

  def look_up_place_later
    if location.present?
      PlaceLookupJob.perform_later(self)
    elsif google_place_id
      update_column(:google_place_id, nil)
    end
  end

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

  def booking_url_is_a_web_link
    uri = URI.parse(booking_url)
    return if uri.is_a?(URI::HTTP) && uri.host.present?

    errors.add(:booking_url, "must be a web link (https://…)")
  rescue URI::InvalidURIError
    errors.add(:booking_url, "must be a web link (https://…)")
  end

  # Guests only add ideas while the event is open (the model lock, like votes and RSVP),
  # and at most GUEST_SUGGESTION_LIMIT each.
  def guest_suggestion_allowed
    if event&.final_plan?
      errors.add(:base, "The plan is final, so new ideas are closed")
    elsif suggested_by && Activity.where(suggested_by: suggested_by).count >= GUEST_SUGGESTION_LIMIT
      errors.add(:base, "You can suggest up to #{GUEST_SUGGESTION_LIMIT} ideas")
    end
  end
end
