class CreateAvailabilities < ActiveRecord::Migration[8.1]
  def change
    create_table :availabilities do |t|
      t.references :participant, null: false, foreign_key: true
      t.date :available_on, null: false

      t.timestamps
    end
    add_index :availabilities, [:participant_id, :available_on], unique: true
  end
end
