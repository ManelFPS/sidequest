require "test_helper"

# Signed-in home page (#114, rebuilt 17 Dec): greeting banner, upcoming quest cards, groups.
class HomePageTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Date.new(2027, 1, 1)
    @event = create_event # planning window 10–20 Jan 2027, so it's upcoming
    sign_in @event.organizer
  end

  test "shows the greeting banner, upcoming quests as cards and groups" do
    get root_path

    assert_response :success
    assert_select ".home-banner h1", /Good (morning|afternoon|evening),/
    # One group: "Create a SideQuest" goes straight to its new quest form.
    assert_select ".home-banner a[href=?]", new_group_event_path(@event.group), text: "+ Create a SideQuest"
    # Each upcoming quest is a card linking to it, naming its group.
    assert_select ".quest-card a.stretched-link[href=?]", event_path(@event), text: "Weekend trip"
    assert_select ".quest-card", text: /Friends · 10 – 20 Jan/
    assert_select ".quest-card .icon-tile--violet[title=?]", "Still planning"
    assert_select ".home-inspiration", count: 0 # taken off Home on 17 Dec
    assert_select "h2", "Your groups"
    assert_select ".group-band--card .group-band__name", "Friends" # Home's group cards: the name on the band
    assert_select "a[href=?]", group_path(@event.group), text: "View group →"
    assert_select ".sidebar a.sidebar-link.active", text: "Home"
  end

  test "a finalized quest's card shows its idea's icon and the plan's time" do
    bowling = @event.activities.create!(title: "Bowling", category: "games")
    @event.update_columns(status: "finalized", selected_activity_id: bowling.id,
                          scheduled_at: Time.zone.local(2027, 1, 12, 19))

    get root_path

    assert_select ".quest-card .icon-tile--band.icon-tile--violet[title=Games]"
    assert_select ".quest-card", text: /Tue, 12 Jan · 19:00/
  end

  test "groups are shown most recently active first" do
    older = Group.create!(user: @event.organizer, name: "Aardvarks", created_at: 1.month.ago)
    older.events.create!(name: "Old plan", earliest_date: Date.new(2027, 1, 10),
                         latest_date: Date.new(2027, 1, 20), created_at: 1.month.ago)
    Group.create!(user: @event.organizer, name: "Brand new", created_at: 1.day.ago) # no quests yet

    get root_path

    names = css_select(".group-band--card .group-band__name").map { |name| name.text.strip }
    assert_equal ["Friends", "Brand new", "Aardvarks"], names
  end

  test "without groups, Create a SideQuest starts with a new group" do
    @event.group.destroy!

    get root_path

    assert_select ".home-banner a[href=?]", new_group_path
    assert_select ".quest-card", 0
    assert_select "h3", "Nothing planned yet!"
  end

  test "a finalized event whose day has passed shows as completed" do
    @event.update_columns(status: "finalized", scheduled_at: Time.zone.local(2027, 1, 12, 19))
    travel_to Date.new(2027, 1, 14)

    get root_path

    assert @event.reload.completed?
  end
end
