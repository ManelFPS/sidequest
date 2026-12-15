class AddSuggestedByToActivities < ActiveRecord::Migration[8.1]
  # The guest (participant) who suggested an idea. Removing them keeps the idea.
  def change
    add_reference :activities, :suggested_by, foreign_key: { to_table: :participants, on_delete: :nullify }
  end
end
