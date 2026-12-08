class CreateEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :events do |t|
      t.references :group, null: false, foreign_key: true
      t.string :name, null: false
      t.text :description
      t.integer :status, null: false, default: 0
      t.date :earliest_date, null: false
      t.date :latest_date, null: false
      t.datetime :scheduled_at

      t.timestamps
    end
  end
end
