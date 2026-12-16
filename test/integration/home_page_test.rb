require "test_helper"

# Signed-in home page (#114): welcome banner, upcoming events, groups and the sidebar.
class HomePageTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Date.new(2027, 1, 1)
    @event = create_event # planning window 10–20 Jan 2027, so it's upcoming
    sign_in @event.organizer
  end

  test "shows the welcome banner, upcoming events, groups and the sidebar with Home" do
    get root_path

    assert_response :success
    assert_select "h1", /Welcome back/
    assert_select "section[style*='sidequest_banner'][style*='background-image']"
    # Upcoming events come from every group, so each row names its group.
    assert_select "a.stretched-link[href=?]", event_path(@event), "Friends - Weekend trip"
    assert_select "h2", "Your groups"
    assert_select ".sidebar a.sidebar-link.active", text: "Home"
    # The whole inspiration picture links to planning an event.
    assert_select "a[href=?] img[alt=?]", groups_path, "Need inspiration? Plan an event"
  end

  test "a finalized event whose day has passed shows as completed" do
    @event.update_columns(status: "finalized", scheduled_at: Time.zone.local(2027, 1, 12, 19))
    travel_to Date.new(2027, 1, 14)

    get root_path

    assert @event.reload.completed?
  end
end
