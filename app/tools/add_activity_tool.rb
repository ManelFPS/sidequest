class AddActivityTool < RubyLLM::Tool
  description "Adds a new activity to the current event. " \
              "Only use this when the user asks you to add, save or create activities."

  parameter :title,       description: "Short name of the activity, e.g. 'Bowling at Strike Lanes'"
  parameter :description, description: "One or two sentences describing the activity"
  parameter :location,    description: "Where the activity takes place (venue and/or city)"
  parameter :price,       type: :number, description: "Estimated price per person in euros"
  parameter :reasoning,   description: "Why this activity fits the group's preferences, budgets and availabilities"

  def initialize(event)
    @event = event
  end

  def execute(title:, description:, location:, price:, reasoning:)
    if @event.activities.where("LOWER(title) = ?", title.downcase).exists?
      return { error: "An activity called '#{title}' already exists for this event." }
    end

    activity = @event.activities.create!(
      title: title,
      description: description,
      location: location,
      price: price,
      reasoning: reasoning,
      source: :ai, # ← change if your enum uses another name
      published: true
    )

    { success: true, message: "Added '#{activity.title}' to the event." }
  rescue ActiveRecord::RecordInvalid => e
    { error: e.message }
  end
end
