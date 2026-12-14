class AddAvatarToUsers < ActiveRecord::Migration[8.1]
  # users.avatar: the avatar image the user picked (ApplicationHelper::AVATAR_IMAGES),
  # or null for a random one. user_photos: their own photo, like group_photos.
  def change
    add_column :users, :avatar, :string

    create_table :user_photos do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.binary :data, null: false

      t.timestamps
    end
  end
end
