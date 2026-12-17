# Serves a group's uploaded photo, to its organizer only.
class GroupPhotosController < ApplicationController
  def show
    group = current_user.groups.find(params[:group_id])
    photo = GroupPhoto.find_by!(group: group)

    expires_in 1.year # the URL changes with the photo (GroupsHelper#group_photo_source)
    send_data photo.data, type: "image/webp", disposition: "inline"
  end
end
