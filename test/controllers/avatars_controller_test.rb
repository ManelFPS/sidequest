require "test_helper"

# The profile photo: random by default, or a picked avatar, or the user's own photo.
class AvatarsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_organizer
    sign_in @user
  end

  test "the profile page offers every avatar, with the random one chosen by default" do
    get edit_user_registration_path

    assert_select "input[type=radio][name=avatar]", ApplicationHelper::AVATAR_IMAGES.size + 1
    assert_select "#avatar_random[checked]"
    assert_select "img#sidebar-avatar"
  end

  test "a picked avatar stays after a refresh, until random is chosen again" do
    patch avatar_path, params: { avatar: "avatar3.jpg" }
    assert_redirected_to edit_user_registration_path

    2.times do
      get groups_path
      assert_select "img.sidebar-avatar[src*=avatar3]"
      assert_select "img#sidebar-avatar", 0 # a new id, so Turbo replaces the old image
    end

    patch avatar_path, params: { avatar: "" }
    get groups_path
    assert_select "img#sidebar-avatar"
  end

  test "an uploaded photo is cropped to a square, and picking an avatar removes it" do
    patch avatar_path, params: { photo: fixture_file_upload("photo.png", "image/png") }

    get groups_path
    get css_select("img.sidebar-avatar").first["src"]
    assert_equal "image/webp", response.media_type
    assert_equal [256, 256], Vips::Image.new_from_buffer(response.body, "").size

    patch avatar_path, params: { avatar: "avatar3.jpg" }
    assert_nil @user.reload.photo
    get avatar_path
    assert_response :not_found
  end

  test "a file that isn't an image and an unknown avatar are refused" do
    fake = Rack::Test::UploadedFile.new(StringIO.new("not an image"), "image/png", original_filename: "fake.png")
    patch avatar_path, params: { photo: fake }
    follow_redirect!
    assert_select ".alert", /Photo must be a JPG, PNG or WebP image/
    assert_nil @user.reload.photo

    patch avatar_path, params: { avatar: "../secret.png" }
    assert_nil @user.reload.avatar
  end

  test "users only get their own photo, and it is deleted with the account" do
    patch avatar_path, params: { photo: fixture_file_upload("photo.png", "image/png") }
    other = create_organizer(email: "other@example.com")
    sign_in other
    get avatar_path
    assert_response :not_found

    @user.reload.destroy!
    assert_equal 0, UserPhoto.count
  end
end
