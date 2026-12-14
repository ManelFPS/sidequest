class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  validates :name, presence: true

  has_many :groups, dependent: :destroy
  has_many :events, through: :groups
  has_many :participants

  # Their own profile photo, shown instead of an avatar (AvatarsHelper).
  has_one :photo, -> { without_data }, class_name: "UserPhoto", dependent: :delete
end
