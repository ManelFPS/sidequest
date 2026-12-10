module EventsHelper
  # Status pill for an event: lime once the plan is final, grey while it's open.
  def event_status_badge(event)
    colours = event.final_plan? ? "bg-primary-subtle text-primary" : "border text-body-secondary"
    tag.span(event.status.humanize, class: "badge rounded-pill fw-medium #{colours}")
  end
end
