# The real photo of an activity's place (GooglePlaces), loaded lazily into a turbo frame.
# Dormant since 16 Dec: pages show category icon tiles instead and no longer link here.
# Delete after the demo, with GooglePlaces, PlaceLookupJob and their tests (#106).
# Like CalendarsController, the link itself is the key: a signed activity id that expires,
# so guests without an account can load it too. It only ever shows a public photo.
class PlacePhotosController < ApplicationController
  skip_before_action :authenticate_user!

  # The look of each spot that shows a picture (never taken from the URL as a CSS class).
  VARIANTS = {
    "card" => "activity-picture",
    "banner" => "activity-picture-banner quest-ticket__picture"
  }.freeze

  def show
    @activity = Activity.find_signed(params[:id], purpose: :place_photo)
    return head :not_found unless @activity

    @variant = VARIANTS.key?(params[:variant]) ? params[:variant] : "card"
    @css_class = VARIANTS[@variant]
    @photo = GooglePlaces.new.photo(@activity.google_place_id)
  end
end
