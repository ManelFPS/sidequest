class CreateActivities < ActiveRecord::Migration[8.1]
  def change
    create_table :activities do |t|
      t.references :event, null: false, foreign_key: true
      t.string :title, null: false
      t.text :description
      t.string :location
      t.decimal :price, precision: 10, scale: 2
      t.text :reasoning
      t.integer :source, null: false, default: 0
      t.boolean :published, null: false, default: false

      t.timestamps
    end
  end
end
