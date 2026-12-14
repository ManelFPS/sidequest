class AddSuggestionsToAiMessages < ActiveRecord::Migration[8.1]
  def change
    add_column :ai_messages, :suggestions, :jsonb, default: [], null: false
  end
end
