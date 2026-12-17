class SuggestActivityTool < RubyLLM::Tool
  description "Shows ONE activity to the user as a card. " \
              "Use it for EVERY activity you mention: new ideas, earlier suggestions " \
              "and activities already in the event. New ones get an 'Add' button, " \
              "activities already in the event are shown as added. " \
              "This does NOT add anything – the user decides with the button."

  parameter :title,       description: "Short, concrete name of ONE activity, ideally with the venue, " \
                                       "e.g. 'Bowling at Strike Lanes'. For activities already in the event, " \
                                       "use exactly their title from the list."
  parameter :description, description: "One or two sentences describing the activity"
  parameter :location,    description: "Where the activity takes place (venue and/or city)"
  parameter :price,       type: :number, description: "Estimated price per person, in the event's currency"
  parameter :reasoning,   description: "Why this activity fits the group's preferences, budgets and availabilities"
  parameter :category,    description: "Kind of activity (picks its icon): exactly one key from this list, " \
                                       "the one that best matches what the group will actually do:\n" \
                                       "#{Activity.category_guide}"

  attr_reader :suggestions

  MAX_CALLS = 8 # after this many tool calls, stop and show what we have

  # new_only: true → the user asked for MORE/NEW ideas, so repeats are refused
  def initialize(event, already_suggested: [], new_only: false)
    @event = event
    @already_suggested = already_suggested.map { |t| t.to_s.downcase }
    @new_only = new_only
    @suggestions = []
    @calls = 0
  end

  def execute(title:, description:, location:, price:, reasoning:, category: nil)
    @calls += 1
    if @calls > MAX_CALLS
      return halt(@suggestions.any? ? "Here are some new ideas:" : "I'm running out of new ideas for now – try asking for a different kind of activity.")
    end

    key = title.downcase

    # No duplicate cards within one answer
    if @suggestions.any? { |s| s["title"].downcase == key }
      return { error: "'#{title}' is already shown as a card in this answer." }
    end

    existing = @event.activities.find_by("LOWER(title) = ?", key)

    # The user wants NEW ideas → refuse anything shown before or already in the event
    if @new_only && (existing || @already_suggested.include?(key))
      return {
        error: "'#{title}' was already suggested or is already in the event. " \
               "The user asked for NEW ideas – suggest a completely different type of activity."
      }
    end

    # Already in the event → show it as "added", using the real data
    if existing
      @suggestions << card(
        existing.title,
        existing.description.presence || description,
        existing.location.presence || location,
        existing.price || price,
        reasoning,
        category: existing.category,
        added: true
      )
      return { success: true, message: "Shown '#{existing.title}' as a card. It is already in the event." }
    end

    # New activities must fit the group's minimum budget
    min_budget = @event.participants.map(&:budget).compact.min
    if min_budget && price.to_f > min_budget
      return {
        error: "'#{title}' costs #{@event.format_money(price)} per person, which is above the group's " \
               "minimum budget of #{@event.format_money(min_budget)}. Suggest a cheaper option instead."
      }
    end

    @suggestions << card(title, description, location, price, reasoning,
                         category: Activity.category_for(category), added: false)
    { success: true, message: "Shown '#{title}' to the user as a card with an Add button." }
  end

  private

  def card(title, description, location, price, reasoning, category:, added:)
    {
      "title" => title,
      "description" => description,
      "location" => location,
      "price" => price&.to_f,
      "reasoning" => reasoning,
      "category" => category,
      "added" => added
    }
  end
end
