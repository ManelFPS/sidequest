class AddActivityTool < RubyLLM::Tool
  description "Adds a new activity to the current event. " \
              "Only use this when the user asks you to add, save or create activities."

  parameter :title,       description: "Short, concrete name of ONE activity, ideally with the venue, " \
                                       "e.g. 'Bowling at Strike Lanes'. No lists or examples in parentheses."
  parameter :description, description: "One or two sentences describing the activity"
  parameter :location,    description: "Where the activity takes place (venue and/or city)"
  parameter :price,       type: :number, description: "Estimated price per person, in the event's currency"
  parameter :reasoning,   description: "Why this activity fits the group's preferences, budgets and availabilities"
  parameter :category,    description: "Kind of activity (picks its picture): exactly one key from this list, " \
                                       "the one that best matches what the group will actually do:\n" \
                                       "#{Activity.category_guide}"

  def initialize(event)
    @event = event
  end

  def execute(title:, description:, location:, price:, reasoning:, category: nil)
    # Finalized events are locked in the controllers only, and this tool runs in a job.
    if @event.final_plan?
      return { error: "This event is finalized; no new activities can be added." }
    end

    # 1. No duplicates
    if @event.activities.where("LOWER(title) = ?", title.downcase).exists?
      return { error: "An activity called '#{title}' already exists for this event." }
    end

    # 2. Never above the lowest budget in the group
    min_budget = @event.participants.map(&:budget).compact.min
    if min_budget && price.to_f > min_budget
      return {
        error: "'#{title}' costs #{@event.format_money(price)} per person, which is above the group's " \
               "minimum budget of #{@event.format_money(min_budget)}. Suggest a cheaper option instead."
      }
    end

    # 3. Save it
    activity = @event.activities.create!(
      title: title,
      description: description,
      location: location,
      price: price,
      reasoning: reasoning,
      category: Activity.category_for(category),
      source: :ai
    )

    { success: true, message: "Added '#{activity.title}' (#{@event.format_money(activity.price)} p.p.) to the event." }
  rescue ActiveRecord::RecordInvalid => e
    { error: e.message }
  end
end
