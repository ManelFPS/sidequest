module ActivitiesHelper
  # Price is euros per person; nil means unknown and 0 means free.
  def activity_price(activity)
    return "Price unknown" if activity.price.nil?
    return "Free" if activity.price.zero?

    "#{number_to_currency(activity.price, unit: '€', strip_insignificant_zeros: true)} per person"
  end
end
