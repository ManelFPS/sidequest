class Group < ApplicationRecord
  # Ready-made pictures to pick from (GroupsHelper#group_band, decided 17 Dec): a band in one of
  # the icon-tile tones with the icon of shared/icons/groups/_<name> as a faint pattern. Group
  # icons differ from the activity category icons (except city), so a group doesn't look like a quest.
  PICTURE_TONES = {
    "friends" => "violet", "campfire" => "amber", "beach" => "blue", "mountains" => "mint",
    "city" => "plum", "dinner" => "amber", "games" => "violet", "sports" => "mint",
    "music" => "plum", "travel" => "teal", "study" => "blue", "birthday" => "plum",
    "family" => "teal", "work" => "teal", "winter" => "blue"
  }.freeze
  PICTURES = PICTURE_TONES.keys.freeze

  belongs_to :user

  has_many :events, dependent: :destroy

  # The organizer's own photo, shown instead of the ready-made picture.
  has_one :photo, -> { without_data }, class_name: "GroupPhoto", dependent: :delete

  # From the form: a new photo file, or a request to remove the current one.
  attr_accessor :photo_upload, :remove_photo

  validates :name, presence: true, uniqueness: { scope: :user_id }
  validates :picture, inclusion: { in: PICTURES }
  validate :shrink_photo_upload, if: :photo_upload

  after_save :update_photo

  def show_photo?
    photo.present? && !remove_photo
  end

  private

  def shrink_photo_upload
    @photo_data = GroupPhoto.shrink(photo_upload)
  rescue GroupPhoto::Invalid => e
    errors.add(:photo_upload, e.message)
  end

  def update_photo
    if photo_upload
      GroupPhoto.find_or_initialize_by(group_id: id).update!(data: @photo_data)
    elsif remove_photo
      GroupPhoto.where(group_id: id).delete_all
    end

    self.photo_upload = self.remove_photo = nil
    association(:photo).reset
  end
end
