class RemoveActivityTool < RubyLLM::Tool
  description "Removes ONE activity from the event. " \
              "Only use it when the user clearly asked to remove or delete that activity."

  parameter :title, description: "Exact title of the activity to remove, as written in the current activities list"

  def initialize(event)
    @event = event
  end

  def execute(title:)
    activity = @event.activities.find_by("LOWER(title) = ?", title.downcase)
    return { error: "There is no activity called '#{title}' in this event. Check the current list." } unless activity

    if @event.selected_activity_id == activity.id
      return { error: "'#{activity.title}' is the selected activity for this event and can't be removed. " \
                      "The organizer has to choose another activity first." }
    end

    activity.destroy!
    { success: true, message: "Removed '#{activity.title}' from the event." }
  rescue ActiveRecord::InvalidForeignKey, ActiveRecord::RecordNotDestroyed => e
    { error: "Couldn't remove '#{title}': #{e.message}" }
  end
end
