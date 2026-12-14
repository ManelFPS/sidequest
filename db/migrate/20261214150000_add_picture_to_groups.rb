class AddPictureToGroups < ActiveRecord::Migration[8.1]
  # The name of a ready-made picture (Group::PICTURES). Existing groups get the default.
  def change
    add_column :groups, :picture, :string, default: "friends", null: false
  end
end
