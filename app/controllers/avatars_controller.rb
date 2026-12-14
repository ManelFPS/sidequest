# The signed-in user's profile photo: their own photo, a picked avatar or a random one.
class AvatarsController < ApplicationController
  # Serves the uploaded photo.
  def show
    photo = UserPhoto.find_by!(user: current_user)

    expires_in 1.year # the URL changes with the photo (AvatarsHelper#avatar_source)
    send_data photo.data, type: "image/webp", disposition: "inline"
  end

  # From the profile page: either a photo file, or an avatar's name ("" = random).
  def update
    if params[:photo].present?
      UserPhoto.find_or_initialize_by(user: current_user).update!(data: UserPhoto.shrink(params[:photo]))
    elsif params.key?(:avatar)
      current_user.update!(avatar: params[:avatar].presence_in(ApplicationHelper::AVATAR_IMAGES))
      UserPhoto.where(user: current_user).delete_all
    end

    redirect_to edit_user_registration_path, notice: "Profile photo updated.", status: :see_other
  rescue UserPhoto::Invalid => e
    redirect_to edit_user_registration_path, alert: "Photo #{e.message}.", status: :see_other
  end
end
