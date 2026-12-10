class CreatePollResponses < ActiveRecord::Migration[8.1]
  def change
    # One ballot per participant per poll.
    create_table :poll_responses do |t|
      t.references :poll, null: false, foreign_key: true
      t.references :participant, null: false, foreign_key: true
      t.boolean :none_of_the_above, null: false, default: false

      t.timestamps
    end

    add_index :poll_responses, %i[poll_id participant_id], unique: true
  end
end
