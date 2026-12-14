module GroupsHelper
  # The group's uploaded photo, or else its ready-made picture.
  def group_image_tag(group, **)
    image_tag(group_image_source(group), alt: "", **)
  end

  private

  def group_image_source(group)
    # v: a new photo gets a new URL, so browsers can cache it for long.
    return group_photo_path(group, v: group.photo.updated_at.to_fs(:usec)) if group.show_photo?

    picture = Group::PICTURES.include?(group.picture) ? group.picture : Group::PICTURES.first
    "groups/#{picture}.svg"
  end
end
