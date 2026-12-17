require "test_helper"

# Real photos of an activity's place (Google Places), with the icon tile as fallback.
# Dormant since 16 Dec (no page links to them); delete with the code after the demo.
# Never calls Google: GooglePlaces is stubbed everywhere.
class PlacePhotosTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  PHOTO = { url: "https://lh3.googleusercontent.com/belem", author: "Ana Silva",
            author_url: "https://maps.google.com/contrib/1" }.freeze

  setup do
    @event = create_event
    @activity = @event.activities.create!(title: "Belém Tower", location: "Lisbon", category: "culture")
    @signed_id = @activity.signed_id(purpose: :place_photo, expires_in: 1.day)
    ENV["GOOGLE_PLACES_API_KEY"] = "test-key"
  end

  teardown { ENV.delete("GOOGLE_PLACES_API_KEY") }

  def fake_places(find: nil, photo: nil)
    fake = Object.new
    fake.define_singleton_method(:find_place_id) { |_query| find }
    fake.define_singleton_method(:photo) { |_place_id| photo }
    fake
  end

  test "without a key nothing is looked up and no request is made" do
    ENV.delete("GOOGLE_PLACES_API_KEY")

    Net::HTTP.stub(:start, ->(*) { flunk "no request expected" }) do
      assert_nil GooglePlaces.new.find_place_id("Belém Tower, Lisbon")
      assert_nil GooglePlaces.new.photo("abc")
    end
    assert_no_enqueued_jobs(only: PlaceLookupJob) { @activity.update!(title: "Jerónimos") }
  end

  test "a failed request gives nil instead of an error" do
    Net::HTTP.stub(:start, ->(*) { raise Net::OpenTimeout }) do
      assert_nil GooglePlaces.new.find_place_id("Belém Tower, Lisbon")
    end
  end

  test "changing the title or location looks the place up again; other changes don't" do
    assert_enqueued_with(job: PlaceLookupJob) { @activity.update!(location: "Belém, Lisbon") }
    assert_no_enqueued_jobs(only: PlaceLookupJob) { @activity.update!(price: 5) }
  end

  test "an activity without a location isn't looked up and loses its old place" do
    @activity.update_column(:google_place_id, "old")

    assert_no_enqueued_jobs(only: PlaceLookupJob) { @activity.update!(location: "") }
    assert_nil @activity.reload.google_place_id
  end

  test "the lookup job saves the place ID, or clears it when nothing matches" do
    GooglePlaces.stub(:new, fake_places(find: "ChIJ123")) { PlaceLookupJob.perform_now(@activity) }
    assert_equal "ChIJ123", @activity.reload.google_place_id

    GooglePlaces.stub(:new, fake_places(find: nil)) { PlaceLookupJob.perform_now(@activity) }
    assert_nil @activity.reload.google_place_id
  end

  test "the photo comes with its author's credit" do
    @activity.update_column(:google_place_id, "ChIJ123")

    GooglePlaces.stub(:new, fake_places(photo: PHOTO)) do
      get place_photo_path(@signed_id, variant: "banner")
    end

    assert_response :success
    assert_select "turbo-frame#place_photo_#{@activity.id}_banner img.activity-picture-banner[src=?]", PHOTO[:url]
    assert_select "figcaption", text: /Photo:\s+Ana Silva\s+· Google Maps/
    assert_select "figcaption a[href=?]", PHOTO[:author_url]
  end

  test "no photo shows the icon tile, and an unknown variant is a card" do
    GooglePlaces.stub(:new, fake_places(photo: nil)) do
      get place_photo_path(@signed_id, variant: "<script>")
    end

    assert_select "turbo-frame#place_photo_#{@activity.id}_card .icon-tile--md.icon-tile--violet"
    assert_select "figcaption", 0
  end

  test "a made-up link is not found" do
    get place_photo_path("made-up", variant: "card")

    assert_response :not_found
  end

  test "the dashboard shows the icon tile, not the photo (Places photos are dormant since 16 Dec)" do
    @activity.update_column(:google_place_id, "ChIJ123")
    sign_in @event.group.user

    get event_path(@event)

    assert_select "#column_activity_#{@activity.id} .icon-tile--violet"
    assert_select "turbo-frame#place_photo_#{@activity.id}_card", 0
  end
end
