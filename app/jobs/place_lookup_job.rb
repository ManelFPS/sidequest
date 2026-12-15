# Finds the Google place for an activity (Activity#look_up_place_later), so its card and
# the final plan can show a real photo. Only the place ID is stored (Google's rules).
class PlaceLookupJob < ApplicationJob
  queue_as :default
  discard_on ActiveJob::DeserializationError # the activity was deleted before the lookup ran

  def perform(activity)
    query = [activity.title, activity.location].compact_blank.join(", ")
    activity.update_column(:google_place_id, GooglePlaces.new.find_place_id(query))

    # Refresh the idea card on the open dashboard, so the photo appears without a reload.
    activity.broadcast_replace_to activity.event, target: ActionView::RecordIdentifier.dom_id(activity, :column),
                                                  partial: "activities/activity_column",
                                                  locals: { activity: activity }
  end
end
