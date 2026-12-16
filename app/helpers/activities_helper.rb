module ActivitiesHelper
  # The dashboard's Ideas card starts open (full cards) up to this many ideas, folded (compact rows) above.
  VISIBLE_IDEAS = 4

  # Price is per person, in the event's currency; nil means unknown and 0 means free.
  def activity_price(activity)
    return "Price unknown" if activity.price.nil?
    return "Free" if activity.price.zero?

    "#{money(activity.price, activity.event)} per person"
  end

  # The drawing for an activity category. Takes the category string, so it works for a saved
  # Activity and for a SideKick suggestion card (a hash); anything unknown shows "other".
  def activity_image_tag(category, **)
    picture = Activity::CATEGORIES.fetch(category.to_s, Activity::CATEGORIES["other"])[:picture]
    image_tag(picture, alt: "", **)
  end

  # The activity's picture: its category drawing, swapped for a real photo of the place when
  # Google has one (PlacePhotosController, loaded lazily so the page itself stays fast).
  # variant: "card" (dashboard idea cards) or "banner" (the final plan ticket).
  def activity_picture(activity, variant:)
    css_class = PlacePhotosController::VARIANTS.fetch(variant)
    drawing = activity_image_tag(activity.category, class: css_class)
    return drawing unless activity.google_place_id.present? && GooglePlaces.enabled?

    signed_id = activity.signed_id(purpose: :place_photo, expires_in: 1.day)
    turbo_frame_tag place_photo_frame_id(activity, variant),
                    src: place_photo_path(signed_id, variant: variant), loading: :lazy do
      drawing
    end
  end

  def place_photo_frame_id(activity, variant)
    "place_photo_#{activity.id}_#{variant}"
  end

  # The badge on an idea card: who added it.
  def activity_source_label(activity)
    if activity.ai?
      "✦ SideKick"
    elsif activity.guest?
      "Suggested by #{activity.suggested_by&.name || 'a guest'}"
    else
      "Added by you"
    end
  end

  def activity_category_options
    Activity::CATEGORIES.map { |key, category| [category[:label], key] }
  end

  # Opens a Google Maps search for the activity – always leads to real results
  def activity_maps_url(title, location)
    query = [title, location].compact_blank.join(", ")
    "https://www.google.com/maps/search/?api=1&query=#{CGI.escape(query)}"
  end
end
