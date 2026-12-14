module AvatarsHelper
  # What the user chose: their own photo, an avatar they picked, or else a random one.
  def avatar_source
    photo = current_user.photo
    return avatar_path(v: photo.updated_at.to_fs(:usec)) if photo

    current_user.avatar.presence_in(ApplicationHelper::AVATAR_IMAGES) || sidebar_avatar
  end

  # The sidebar image is kept between pages (data-turbo-permanent) as long as its id
  # stays the same, so a chosen image needs its own id to replace the previous one.
  def avatar_dom_id
    return "sidebar-avatar-photo-#{current_user.photo.updated_at.to_fs(:usec)}" if current_user.photo
    return "sidebar-avatar-#{current_user.avatar.parameterize}" if current_user.avatar

    "sidebar-avatar"
  end
end
