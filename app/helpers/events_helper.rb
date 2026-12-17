module EventsHelper
  # Why "Make it final" is prefilled (Event#suggested_plan, minus fields the organizer just
  # typed), or nil when nothing is suggested.
  def finalize_suggestion_hint(event, suggestion)
    parts = []
    if suggestion[:activity]
      parts << "#{suggestion[:activity].title} (top of \"#{suggestion[:activity_poll].question}\")"
    end
    parts << suggestion_time_text(event, suggestion) if suggestion[:starts_at]
    "Suggested: #{parts.join(' on ')}." if parts.any?
  end

  def suggestion_time_text(event, suggestion)
    day = suggestion[:starts_at].strftime("%a %-d %b")
    if suggestion[:date_poll]
      "#{day}, #{suggestion[:starts_at].strftime('%H:%M')} (top of \"#{suggestion[:date_poll].question}\")"
    else
      "#{day}, when #{suggestion[:free_count]} of #{event.participants.active.count} are free. Pick a time"
    end
  end

  # The "next step" strip on the open dashboard (events/_next_steps): one hash per step with
  # label, detail, state (:done, :partial or :todo), anchor (the card it links to) and next.
  # The next step is the first one not started yet, else "Make it final": not everyone has
  # to answer before finalizing, so partial answers don't hold anything up.
  def planning_steps(event)
    # Guests only: the organizer's own participant (Join in) doesn't count, as in Event#waiting_on.
    guests = event.participants.active.reject { |participant| participant.user_id == event.group.user_id }
    guest_count = guests.size
    answered = guests.count(&:submitted?)
    ideas = event.activities.count
    polls = event.polls.count

    steps = [
      { label: "Invite", detail: pluralize(guest_count, "guest"),
        state: guest_count.positive? ? :done : :todo, anchor: "participants" },
      { label: "Answers", detail: "#{answered} of #{guest_count}",
        state: if answered.zero? then :todo elsif answered == guest_count then :done else :partial end,
        anchor: "participants" },
      { label: "Ideas", detail: pluralize(ideas, "idea"),
        state: ideas.positive? ? :done : :todo, anchor: "ideas" },
      { label: "Vote", detail: pluralize(polls, "poll"),
        state: polls.positive? ? :done : :todo, anchor: "polls" },
      { label: "Make it final", detail: "Pick the plan", state: :todo, anchor: "make-it-final" }
    ]

    next_step = steps.find { |step| step[:state] == :todo }
    steps.each { |step| step[:next] = step.equal?(next_step) }
  end

  # Status pill for an event: lime once the plan is final, grey while it's open.
  def event_status_badge(event)
    colours = event.final_plan? ? "bg-primary-subtle text-primary" : "border text-body-secondary"
    tag.span(event_status_label(event), class: "badge rounded-pill fw-medium #{colours}")
  end

  # The status as users read it: "collecting" is our internal name for an open quest.
  def event_status_label(event)
    event.collecting? ? "Planning" : event.status.humanize
  end
end
