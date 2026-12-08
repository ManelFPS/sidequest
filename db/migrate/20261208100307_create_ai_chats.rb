class CreateAiChats < ActiveRecord::Migration[8.1]
  def change
    create_table :ai_chats do |t|
      t.references :event, null: false, foreign_key: true, index: { unique: true }

      t.timestamps
    end
  end
end
