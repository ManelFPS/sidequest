class CreateGroupPhotos < ActiveRecord::Migration[8.1]
  # Photos live in the database: Heroku's disk is wiped on every deploy and restart.
  # They are shrunk first (GroupPhoto.shrink), so a row is small.
  def change
    create_table :group_photos do |t|
      t.references :group, null: false, foreign_key: true, index: { unique: true }
      t.binary :data, null: false

      t.timestamps
    end
  end
end
