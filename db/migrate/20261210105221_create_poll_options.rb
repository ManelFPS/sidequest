class CreatePollOptions < ActiveRecord::Migration[8.1]
  def change
    create_table :poll_options do |t|
      t.references :poll, null: false, foreign_key: true
      # An option is either an activity (activities poll) or a date/time (dates poll).
      t.references :activity, null: true, foreign_key: true
      t.datetime :starts_at

      t.timestamps
    end

    # PostgreSQL treats NULLs as distinct, so these only bite when the column is set.
    add_index :poll_options, %i[poll_id activity_id], unique: true
    add_index :poll_options, %i[poll_id starts_at], unique: true
  end
end
