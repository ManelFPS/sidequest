# Live updates in production (Action Cable) go through this table with Solid Cable, instead of
# PostgreSQL's NOTIFY, which refuses messages over 8,000 bytes (SideKick replies with idea cards
# are bigger). Same table as db/cable_schema.rb, but in our one database.
class CreateSolidCableMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :solid_cable_messages do |t|
      t.binary :channel, limit: 1024, null: false
      t.binary :payload, limit: 536_870_912, null: false
      t.datetime :created_at, null: false
      t.bigint :channel_hash, null: false
    end
    add_index :solid_cable_messages, :channel_hash
    add_index :solid_cable_messages, :created_at
  end
end
