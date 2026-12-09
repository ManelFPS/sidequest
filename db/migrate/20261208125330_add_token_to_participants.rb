class AddTokenToParticipants < ActiveRecord::Migration[8.1]
  def up
    add_column :participants, :token, :string

    # Give every existing participant a secure random invite token
    # before the column becomes mandatory.
    select_values("SELECT id FROM participants").each do |id|
      execute "UPDATE participants SET token = #{quote(SecureRandom.base58(24))} WHERE id = #{id.to_i}"
    end

    change_column_null :participants, :token, false
    add_index :participants, :token, unique: true
  end

  def down
    remove_index :participants, :token
    remove_column :participants, :token
  end
end
