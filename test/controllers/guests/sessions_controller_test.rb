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
end
