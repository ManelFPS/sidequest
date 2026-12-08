class AddSelectedActivityToEvents < ActiveRecord::Migration[8.1]
  def change
    add_reference :events, :selected_activity, foreign_key: { to_table: :activities }
  end
end
