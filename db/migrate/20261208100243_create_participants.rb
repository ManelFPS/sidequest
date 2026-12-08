class CreateParticipants < ActiveRecord::Migration[8.1]
  def change
    create_table :participants do |t|
      t.references :event, null: false, foreign_key: true
      t.references :user, null: true, foreign_key: true
      t.string :name, null: false
      t.text :preferences
      t.decimal :budget, precision: 10, scale: 2
      t.string :preferred_location
      t.integer :access_version, null: false, default: 0
      t.datetime :access_revoked_at
      t.datetime :submitted_at

      t.timestamps
    end
    add_index :participants, [:event_id, :user_id], unique: true
  end
end
