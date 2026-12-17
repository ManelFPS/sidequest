require "test_helper"

class Guests::SessionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @event = create_event
    @participant = @event.participants.create!(name: "Sam")
  end

  test "a guest can open their invite link without an account" do
    get guest_invitation_path(token: @participant.token)

    assert_response :success
    assert_match "Sam", response.body
    assert_select "h1", "You're invited to Weekend trip" # no "!": quest names often end with one
  end

  test "guest pages have a header with the logo; the landing page keeps its own" do
    get guest_invitation_path(token: @participant.token)
    assert_select "header img[alt=SideQuest]", 2 # the dark- and light-mode copies

    get root_path
    assert_select "header img[alt=SideQuest]", 0
  end

  test "an unknown token is rejected" do
    get guest_invitation_path(token: "not-a-real-token")

    assert_redirected_to root_path
  end

  test "a revoked link is rejected" do
    @participant.revoke_access!

    get guest_invitation_path(token: @participant.token)

    assert_redirected_to root_path
  end

  test "continuing starts a guest session and opens the form" do
    post guest_invitation_path(token: @participant.token)

    assert_redirected_to edit_guests_event_participant_path(@event)
    follow_redirect!
    assert_response :success
  end

  test "a guest who already responded goes to their response page" do
    @participant.update!(submitted_at: Time.current)

    get guest_invitation_path(token: @participant.token)
    assert_match "you've already responded", response.body

    post guest_invitation_path(token: @participant.token)
    assert_redirected_to guests_event_participant_path(@event)
    follow_redirect!
    assert_select "a", "Edit my response"
  end

  test "reopening the link in the same browser skips the invite page" do
    @participant.update!(submitted_at: Time.current)
    post guest_invitation_path(token: @participant.token)

    get guest_invitation_path(token: @participant.token)

    assert_redirected_to guests_event_participant_path(@event)
    follow_redirect!
    assert_select "h5", "Your response"
  end

  test "another participant's link in the same browser still shows the invite page" do
    other = @event.participants.create!(name: "Kim")
    post guest_invitation_path(token: @participant.token)

    get guest_invitation_path(token: other.token)

    assert_response :success
    assert_match "Continue as Kim", response.body
  end

  test "a finalized event's invite link shows the plan without starting a session" do
    finalize_event

    get guest_invitation_path(token: @participant.token)

    assert_response :success
    assert_match "Bowling", response.body
    assert_select "h5", "Who's coming"
    assert_select "form[action=?] button", guest_invitation_path(token: @participant.token),
                  text: "Reply: are you coming?"
    assert_nil session[:guest_participant_token]
  end

  test "on a finalized event, continuing goes to the guest's own page" do
    finalize_event

    post guest_invitation_path(token: @participant.token)

    assert_redirected_to guests_event_participant_path(@event)
    follow_redirect!
    assert_select "h5", "Are you coming?"
  end

  private

  def finalize_event
    activity = @event.activities.create!(title: "Bowling")
    @event.update_columns(status: Event.statuses[:finalized], selected_activity_id: activity.id,
                          scheduled_at: Time.zone.local(2027, 1, 15, 19))
  end
end
