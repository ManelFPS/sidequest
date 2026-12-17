module ActivitiesHelper
  # The dashboard's Ideas card starts open (full cards) up to this many ideas, folded (compact rows) above.
  VISIBLE_IDEAS = 4

  # Price is per person, in the event's currency; nil means unknown and 0 means free.
  def activity_price(activity)
    return "Price unknown" if activity.price.nil?
    return "Free" if activity.price.zero?

    "#{money(activity.price, activity.event)} per person"
  end

  # The icon tile for an activity category: a rounded square in the category's tone with its
  # line icon (Activity::CATEGORIES, components/_icon_tile.scss). Takes the category string, so
  # it works for a saved Activity and for a SideKick suggestion card (a hash); anything unknown
  # shows "other". size: :sm (compact rows, SideKick cards), :md (idea cards), :band (ticket).
  def activity_icon_tile(category, size: :md)
    key = Activity::CATEGORIES.key?(category.to_s) ? category.to_s : "other"
    tone = Activity::CATEGORIES[key][:tone]

    tag.span render("shared/icons/categories/#{key}"),
             class: "icon-tile icon-tile--#{tone} icon-tile--#{size}",
             title: Activity::CATEGORIES[key][:label]
  end

  # Google Places photos (#106) are dormant since 16 Dec (icon tiles instead); only
  # PlacePhotosController still uses this. Delete with it after the demo.
  def place_photo_frame_id(activity, variant)
    "place_photo_#{activity.id}_#{variant}"
  end

  # The badge on an idea card: who added it.
  def activity_source_label(activity)
    if activity.ai?
      safe_join([render("shared/icons/sidekick"), " SideKick"])
    elsif activity.guest?
      "Suggested by #{activity.suggested_by&.name || 'a guest'}"
    else
      "Added by you"
    end
  end

  # Opens a Google Maps search for the activity – always leads to real results
  def activity_maps_url(title, location)
    query = [title, location].compact_blank.join(", ")
    "https://www.google.com/maps/search/?api=1&query=#{CGI.escape(query)}"
  end
end
