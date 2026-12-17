require "test_helper"

class GroupsControllerTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Date.new(2027, 1, 1)
    @organizer = create_organizer
    @event = create_event(user: @organizer) # in group "Friends"
    @group = @event.group
    sign_in @organizer
  end

  test "My groups shows each group with its latest event, and a way to start one" do
    empty_group = @organizer.groups.create!(name: "Climbing crew")

    get groups_path

    assert_response :success
    assert_select "h5", "Friends"
    assert_match "1 quest", response.body
    assert_match "Weekend trip", response.body
    # Upcoming events are on Home, not here.
    assert_select "h5", text: "Upcoming events", count: 0
    assert_select "h5", "Climbing crew"
    assert_select "a[href=?]", new_group_event_path(empty_group), "New quest →"
    assert_select ".sidebar-user-name", "Organizer" # the user's name, not their email
    # Phones: the ☰ button opens the sidebar as a slide-in menu.
    assert_select "button[data-bs-toggle=offcanvas][data-bs-target='#app-sidebar']"
    assert_select "aside#app-sidebar.offcanvas-lg"
    # The logo in the phone top bar and the sidebar, one copy per theme each.
    assert_select ".app-topbar .sq-logo img[alt=SideQuest]", 2
    assert_select "aside#app-sidebar .sq-logo img[alt=SideQuest]", 2
    # Both logos lead to Home.
    assert_select ".app-topbar a[href='/'] .sq-logo"
    assert_select "aside#app-sidebar a[href='/'] .sq-logo"
  end

  test "the sidebar avatar changes on a refresh but not on Turbo visits" do
    avatars = 5.times.map do
      get groups_path
      css_select("img#sidebar-avatar").first["src"]
    end
    assert avatars.each_cons(2).none? { |a, b| a == b }, "same avatar twice in a row: #{avatars}"

    get groups_path, headers: { "X-Turbo-Request-Id" => "1" }
    assert_equal avatars.last, css_select("img#sidebar-avatar").first["src"]
  end

  test "the group page lists events with their progress and links to a new event" do
    @event.participants.create!(name: "Sam", submitted_at: Time.current)
    @event.participants.create!(name: "Kim")

    get group_path(@group)

    assert_response :success
    assert_select "h1", "Friends"
    assert_match "Possible dates: 10 Jan – 20 Jan · 2 guests · 1 responded", response.body
    assert_select "a.stretched-link[href=?]", event_path(@event), "Weekend trip" # the whole row links to it
    assert_select ".icon-tile--sm.icon-tile--violet[title=?]", "Still planning" # open: the calendar tile
    assert_select "a[href=?]", new_group_event_path(@group), "New quest"
  end

  test "the group page shows the plan of a finalized event" do
    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))

    get group_path(@group)

    assert_match "Fri 15 Jan · 19:00 · Bowling · 0 going", response.body
    assert_select ".icon-tile--sm[title=Other]" # final: the chosen idea's icon
  end

  test "the organizer creates, renames and deletes a group" do
    post groups_path, params: { group: { name: "Uni friends" } }
    group = @organizer.groups.find_by!(name: "Uni friends")
    assert_redirected_to new_group_event_path(group) # straight on to its first event

    patch group_path(group), params: { group: { name: "Uni crew" } }
    assert_equal "Uni crew", group.reload.name

    delete group_path(@group) # has an event: deleted with it
    assert_redirected_to groups_path
    assert_not Event.exists?(@event.id)
  end

  test "another organizer's group is not found" do
    other_group = create_organizer(email: "other@example.com").groups.create!(name: "Theirs")

    get group_path(other_group)
    assert_response :not_found

    delete group_path(other_group)
    assert Group.exists?(other_group.id)
  end
end
