module ActivitiesHelper
  # Price is euros per person; nil means unknown and 0 means free.
  def activity_price(activity)
    return "Price unknown" if activity.price.nil?
    return "Free" if activity.price.zero?

    "#{number_to_currency(activity.price, unit: '€', strip_insignificant_zeros: true)} per person"
  end

  # Opens a Google Maps search for the activity – always leads to real results
  def activity_maps_url(title, location)
    query = [title, location].compact_blank.join(", ")
    "https://www.google.com/maps/search/?api=1&query=#{CGI.escape(query)}"
  end
end
