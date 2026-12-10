class CreatePolls < ActiveRecord::Migration[8.1]
  def change
    create_table :polls do |t|
      t.references :event, null: false, foreign_key: true
      t.string :question, null: false
      t.integer :kind, null: false, default: 0

      t.timestamps
    end
  end
end
