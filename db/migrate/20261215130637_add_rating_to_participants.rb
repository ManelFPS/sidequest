class AddRatingToParticipants < ActiveRecord::Migration[8.1]
  def change
    add_column :participants, :rating, :integer
    add_column :participants, :rating_comment, :text
  end
end
