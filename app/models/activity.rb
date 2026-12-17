class Activity < ApplicationRecord
  # Each category has a label (for the form), an icon tile (ActivitiesHelper#activity_icon_tile:
  # the icon is shared/icons/categories/_<key>, the tone one of the colour families in
  # components/_icon_tile.scss) and a hint telling SideKick what belongs in it
  # (Activity.category_guide). "other" is the fallback. 24 on purpose (decided 16 Dec): more
  # would give SideKick near-duplicates to choose between; rarer kinds fit a broader one.
  CATEGORIES = {
    "outdoors" => { label: "Outdoors & nature", tone: "mint",
                    hint: "hiking, picnics, parks, gardens, nature walks, bike rides, zoos" },
    "beach" => { label: "Beach & water", tone: "blue",
                 hint: "beach days, swimming, surfing, kayaking, boat trips" },
    "food" => { label: "Food & dinner", tone: "amber",
                hint: "restaurants, dinners, food markets, food tours" },
    "cafe" => { label: "Café & brunch", tone: "teal",
                hint: "coffee, brunch, bakeries, tea rooms, dessert spots" },
    "drinks" => { label: "Drinks & bars", tone: "plum",
                  hint: "bars, pubs, wine or beer tasting, rooftop drinks" },
    "culture" => { label: "Museum & culture", tone: "violet",
                   hint: "museums, galleries, exhibitions, monuments, historic sites" },
    "cinema" => { label: "Cinema", tone: "teal",
                  hint: "films at the cinema, open-air screenings, film festivals" },
    "theatre" => { label: "Theatre & shows", tone: "plum",
                   hint: "theatre, musicals, opera, ballet, dance or circus shows" },
    "comedy" => { label: "Comedy", tone: "amber",
                  hint: "stand-up comedy, comedy clubs, improv shows" },
    "music" => { label: "Music & concerts", tone: "violet",
                 hint: "concerts, live music, festivals, DJ sets" },
    "karaoke" => { label: "Karaoke", tone: "plum",
                   hint: "karaoke bars, private karaoke rooms" },
    "games" => { label: "Games", tone: "violet",
                 hint: "board games, card games, trivia or quiz nights, bowling, mini golf" },
    "escape_room" => { label: "Escape room", tone: "mint",
                       hint: "escape rooms, puzzle rooms, murder mystery games" },
    "video_games" => { label: "Video games & arcade", tone: "blue",
                       hint: "arcades, video game bars, VR experiences, gaming nights" },
    "watch_party" => { label: "Watch party", tone: "teal",
                       hint: "watching a match, a film or a series finale together, at home or in a bar" },
    "sports" => { label: "Sports", tone: "amber",
                  hint: "football, padel, climbing, running, gym classes, karting" },
    "wellness" => { label: "Wellness & spa", tone: "mint",
                    hint: "spas, saunas, yoga, massages, hot springs" },
    "workshop" => { label: "Workshop & class", tone: "teal",
                    hint: "cooking classes, pottery, painting, crafts, any hands-on class" },
    "city" => { label: "City & sightseeing", tone: "blue",
                hint: "city walks, sightseeing, guided tours, viewpoints, shopping" },
    "party" => { label: "Party", tone: "plum",
                 hint: "birthdays, house parties, nightclubs, dancing" },
    "camping" => { label: "Camping", tone: "mint",
                   hint: "camping, campfires, overnight trips in nature" },
    "winter" => { label: "Snow & winter", tone: "blue",
                  hint: "skiing, snowboarding, ice skating, snow trips" },
    "trip" => { label: "Day trip", tone: "amber",
                hint: "day trips or weekends to another town, road trips, theme parks" },
    "other" => { label: "Other", tone: "violet",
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
  # Live refresh (Event#live_stream): the open dashboard and guest pages reload themselves. Ideas (also by guests or SideKick).
  after_commit -> { event&.refresh_live_pages }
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
    refresh_suggestion_cards
  end

  def broadcast_removal
    broadcast_remove_to event, target: "column_activity_#{id}"   # card on the event page
    broadcast_activities_card                                    # side panel in the chat
    refresh_suggestion_cards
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

  # Re-renders every chat message that shows a card for this idea
  def refresh_suggestion_cards
    chat = event.ai_chat
    return unless chat

    chat.ai_messages.where(role: "assistant").find_each do |message|
      next unless message.suggestions.any? { |s| s["title"].to_s.casecmp?(title) }

      message.broadcast_replace_to chat,
                                   partial: "ai_messages/ai_message",
                                   locals: { ai_message: message }
    end
  end
end
