class AddBookingUrlToActivities < ActiveRecord::Migration[8.1]
  def change
    add_column :activities, :booking_url, :string
  end
end
