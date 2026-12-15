class RemoveActivityTool < RubyLLM::Tool
  description "Removes ONE activity from the event. " \
              "Only use it when the user clearly asked to remove or delete that activity. " \
              "The first time it removes nothing and asks you to get the user's confirmation."

  parameter :title, description: "Exact title of the activity to remove, as written in the current activities list"

  # confirmed: the user's current message is a clear "yes" (checked by AiChatResponder, not by the AI).
  # previous_reply: SideKick's answer before it; only activities named there can be removed.
  def initialize(event, confirmed: false, previous_reply: "")
    @event = event
    @confirmed = confirmed
    @previous_reply = previous_reply.to_s.downcase
  end

  def execute(title:)
    # Final plans are locked in the controllers only, and this tool runs in a job.
    return { error: "This event's plan is final; activities can't be removed any more." } if @event.final_plan?

    activity = @event.activities.find_by("LOWER(title) = ?", title.downcase)
    return { error: "There is no activity called '#{title}' in this event. Check the current list." } unless activity

    if @event.selected_activity_id == activity.id
      return { error: "'#{activity.title}' is the selected activity for this event and can't be removed. " \
                      "The organizer has to choose another activity first." }
    end

    return confirmation_needed(activity) unless confirmed_for?(activity)

    activity.destroy!
    { success: true, message: "Removed '#{activity.title}' from the event." }
  rescue ActiveRecord::InvalidForeignKey, ActiveRecord::RecordNotDestroyed => e
    { error: "Couldn't remove '#{title}': #{e.message}" }
  end

  private

  def confirmed_for?(activity)
    @confirmed && @previous_reply.include?(activity.title.downcase)
  end

  def confirmation_needed(activity)
    votes = PollChoice.joins(:poll_option).where(poll_options: { activity_id: activity.id }).count
    lost = votes.positive? ? " and its #{votes} poll #{'vote'.pluralize(votes)}" : ""

    {
      confirmation_needed: true,
      message: "Nothing was removed yet. Tell the user you would remove '#{activity.title}'#{lost}, " \
               "and ask them to reply \"yes\" to confirm. Don't call this tool again until they do."
    }
  end
end
