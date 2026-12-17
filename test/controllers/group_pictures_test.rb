require "test_helper"

# Groups show a ready-made picture (a band in its tone with its icon) or the organizer's own photo.
class GroupPicturesTest < ActionDispatch::IntegrationTest
  setup do
    @organizer = create_organizer
    @group = @organizer.groups.create!(name: "Friends")
    sign_in @organizer
  end

  test "the organizer picks a ready-made picture, shown on My groups and the group page" do
    get new_group_path
    Group::PICTURES.each do |picture| # each option shows its band, and the preview to swap in
      tone = Group::PICTURE_TONES[picture]
      assert_select "input[type=radio][value=#{picture}] + label .group-band--option.icon-tile--#{tone} svg"
      assert_select "input[type=radio][value=#{picture}] + label template[data-picture-picker-band]"
    end
    assert_select "input[type=radio][value=friends][checked]"

    patch group_path(@group), params: { group: { picture: "beach" } }
    assert_equal "beach", @group.reload.picture

    get groups_path
    assert_select ".group-band--card.icon-tile--blue[style*='--band-pattern']"
    get group_path(@group)
    assert_select ".group-band--banner.icon-tile--blue"

    patch group_path(@group), params: { group: { picture: "unknown" } }
    assert_response :unprocessable_entity
    assert_equal "beach", @group.reload.picture
  end

  test "the organizer uploads a photo, and replaces it with a ready-made picture" do
    patch group_path(@group), params: { group: { photo_upload: fixture_file_upload("photo.png", "image/png") } }
    assert_redirected_to group_path(@group)
    assert @group.reload.photo

    get groups_path
    assert_select ".group-band--photo img.group-band__photo[src*='/photo']"
    get edit_group_path(@group)
    assert_select "input[type=radio][checked]", 0

    # The resized photo really loads.
    get css_select(".group-band--banner img.group-band__photo").first["src"]
    assert_response :success
    assert_equal "image/webp", response.media_type
    assert_equal [1280, 480], Vips::Image.new_from_buffer(response.body, "").size

    patch group_path(@group), params: { group: { name: "Renamed" } }
    assert @group.reload.photo, "renaming must keep the photo"

    patch group_path(@group), params: { group: { picture: "beach" } }
    assert_not @group.reload.photo
    get group_path(@group)
    assert_select ".group-band--banner.icon-tile--blue"
  end

  test "a photo that isn't an image or is too big is refused" do
    fake = Rack::Test::UploadedFile.new(StringIO.new("not an image"), "image/png", original_filename: "fake.png")
    patch group_path(@group), params: { group: { photo_upload: fake } }
    assert_response :unprocessable_entity
    assert_select "p.text-danger", "Photo must be a JPG, PNG or WebP image"

    png = file_fixture("photo.png").binread
    too_big = StringIO.new(png + ("0" * 5.megabytes))
    big = Rack::Test::UploadedFile.new(too_big, "image/png", original_filename: "big.png")
    post groups_path, params: { group: { name: "Big", picture: "friends", photo_upload: big } }
    assert_response :unprocessable_entity
    assert_select "p.text-danger", "Photo must be smaller than 5 MB"
    assert_not @group.reload.photo
  end

  test "a damaged image is refused and the old photo stays" do
    @group.update!(photo_upload: fixture_file_upload("photo.png", "image/png"))
    damaged = Rack::Test::UploadedFile.new(StringIO.new(file_fixture("photo.png").binread.first(40)),
                                           "image/png", original_filename: "damaged.png")

    patch group_path(@group), params: { group: { photo_upload: damaged } }

    assert_response :unprocessable_entity
    assert_select "p.text-danger", /could not be read/
    assert @group.reload.photo
  end

  test "a photo is only served to its organizer, and is deleted with the group" do
    @group.update!(photo_upload: fixture_file_upload("photo.png", "image/png"))

    sign_in create_organizer(email: "other@example.com")
    get group_photo_path(@group)
    assert_response :not_found

    @group.reload.destroy!
    assert_equal 0, GroupPhoto.count
  end
end
