class AddGooglePlaceIdToActivities < ActiveRecord::Migration[8.1]
  def change
    add_column :activities, :google_place_id, :string
  end
end
