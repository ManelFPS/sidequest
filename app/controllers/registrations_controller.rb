# Sign-up, and the profile page (edit/update/destroy).
class RegistrationsController < Devise::RegistrationsController
  private

  def sign_up_params
    params.require(:user).permit(:name, :email, :password, :password_confirmation)
  end

  def account_update_params
    params.require(:user).permit(:name, :email, :password, :password_confirmation, :current_password)
  end

  # The profile page has two forms: details (name, email) and password.
  # Only a new email or password needs the current password, a new name doesn't.
  def update_resource(user, attributes)
    if attributes.key?(:password)
      change_password(user, attributes)
    elsif new_email?(user, attributes)
      user.update_with_password(attributes)
    else
      user.update_without_password(attributes.except(:current_password))
    end
  end

  # Devise ignores an empty new password and reports success; say what's missing instead.
  def change_password(user, attributes)
    return user.update_with_password(attributes) if attributes[:password].present?

    user.errors.add(:password, :blank)
    false
  end

  def new_email?(user, attributes)
    attributes.key?(:email) && attributes[:email].strip.downcase != user.email
  end

  def after_update_path_for(_user)
    edit_user_registration_path
  end
end
