# The user's own profile photo, shown in the sidebar instead of an avatar.
class UserPhoto < ApplicationRecord
  WIDTH = 256
  HEIGHT = 256

  include StoredPhoto

  belongs_to :user
end
