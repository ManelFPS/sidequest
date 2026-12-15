require "test_helper"

# The profile page: Devise's "edit registration", in the app's own layout.
class ProfileTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_organizer # "Organizer", organizer@example.com, password123
    sign_in @user
  end

  test "the sidebar links to the profile page, which shows the saved details" do
    get groups_path
    assert_select ".sidebar-user a[href=?]", edit_user_registration_path, "Profile"

    get edit_user_registration_path
    assert_response :success
    assert_select "aside#app-sidebar"
    assert_select "h1", "Your profile"
    assert_select "input[name='user[name]'][value=Organizer]"
    assert_select "input[name='user[email]'][value='organizer@example.com']"
    ids = css_select("main [id]").map { |element| element["id"] }
    assert_equal ids.uniq, ids, "the two forms must not share ids"
  end

  test "changing the name needs no password" do
    update_profile(name: "Ana", email: @user.email, current_password: "")

    assert_redirected_to edit_user_registration_path
    assert_equal "Ana", @user.reload.name
  end

  test "changing the email needs the current password" do
    update_profile(name: "Organizer", email: "new@example.com", current_password: "")
    assert_response :unprocessable_content
    assert_select "#details_user_current_password.is-invalid"
    assert_select "#password_user_current_password.is-invalid", 0
    assert_equal "organizer@example.com", @user.reload.email

    update_profile(name: "Organizer", email: "new@example.com", current_password: "password123")
    assert_equal "new@example.com", @user.reload.email
  end

  test "changing the password needs the current one, and keeps the user signed in" do
    update_profile(current_password: "wrong", password: "secret456", password_confirmation: "secret456")
    assert_response :unprocessable_content
    assert_select "#password_user_current_password.is-invalid"
    assert @user.reload.valid_password?("password123")

    update_profile(current_password: "password123", password: "", password_confirmation: "")
    assert_response :unprocessable_content
    assert_select "#password_user_password.is-invalid"

    update_profile(current_password: "password123", password: "secret456", password_confirmation: "secret456")
    assert @user.reload.valid_password?("secret456")
    get groups_path
    assert_response :success
  end

  test "the delete button is a small one in the danger zone, with a confirmation" do
    get edit_user_registration_path

    assert_select ".danger-zone form[data-turbo-confirm] button.btn-glass-danger", text: "Delete"
  end

  test "deleting the account deletes the user's groups and events, also after joining one" do
    event = create_event(user: @user)
    event.participants.create!(name: "Organizer", user: @user)

    delete user_registration_path

    assert_redirected_to root_path
    assert_not User.exists?(@user.id)
    assert_not Event.exists?(event.id)
  end

  test "visitors are sent to sign in" do
    sign_out @user
    get edit_user_registration_path
    assert_response :redirect
  end

  private

  def update_profile(**attributes)
    put user_registration_path, params: { user: attributes }
  end
end
