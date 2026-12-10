class CreatePollChoices < ActiveRecord::Migration[8.1]
  def change
    # The ranked options on a ballot: rank 1 = favourite.
    create_table :poll_choices do |t|
      t.references :poll_response, null: false, foreign_key: true
      t.references :poll_option, null: false, foreign_key: true
      t.integer :rank, null: false

      t.timestamps
    end

    add_index :poll_choices, %i[poll_response_id poll_option_id], unique: true
    # No unique index on [poll_response_id, rank]: swapping two ranks would briefly
    # duplicate one mid-update. PollResponse validates ranks are 1..n without repeats.
  end
end
