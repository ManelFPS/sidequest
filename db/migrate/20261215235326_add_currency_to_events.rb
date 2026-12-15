class AddCurrencyToEvents < ActiveRecord::Migration[8.1]
  def change
    # Prices and budgets of an event are in this currency (no conversion). Existing events stay euros.
    add_column :events, :currency, :string, null: false, default: "EUR"
  end
end
