class Group < ApplicationRecord
  # Ready-made pictures to pick from: app/assets/images/groups/<name>.svg
  PICTURES = %w[friends campfire beach mountains city dinner games sports
                music travel study birthday family work winter].freeze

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
