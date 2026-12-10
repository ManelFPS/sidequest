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
    # Finalized events are locked in the controllers only, and this tool runs in a job.
    if @event.final_plan?
      return { error: "This event is finalized; no new activities can be added." }
    end

    if @event.activities.where("LOWER(title) = ?", title.downcase).exists?
      return { error: "An activity called '#{title}' already exists for this event." }
    end

    activity = @event.activities.create!(
      title: title,
      description: description,
      location: location,
      price: price,
      reasoning: reasoning,
      source: :ai,
      published: false # the organizer decides what guests see
    )

    { success: true,
      message: "Added '#{activity.title}' to the activity ideas. It is not published yet: " \
               "the organizer can publish it from the event dashboard." }
  rescue ActiveRecord::RecordInvalid => e
    { error: e.message }
  end
end
