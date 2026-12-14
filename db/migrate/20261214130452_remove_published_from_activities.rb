class RemovePublishedFromActivities < ActiveRecord::Migration[8.1]
  # Publishing was an extra click with no effect for guests: every activity idea
  # can now go into a poll or become the final plan. Type and options are given
  # so the migration can be rolled back.
  def change
    remove_column :activities, :published, :boolean, default: false, null: false
  end
end
