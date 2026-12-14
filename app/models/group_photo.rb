# The organizer's own photo for a group.
class GroupPhoto < ApplicationRecord
  WIDTH = 1280
  HEIGHT = 480

  include StoredPhoto

  belongs_to :group
end
