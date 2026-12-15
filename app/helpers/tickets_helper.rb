module TicketsHelper
  # The countdown on the ticket: big text and the words under it. Counted in whole days,
  # like ticket_controller.js, which takes over in the browser and keeps it ticking.
  def ticket_countdown(event)
    starts_at = event.scheduled_at
    days = ((starts_at - Time.current) / 1.day).floor

    if days.positive? then [days, "#{'day'.pluralize(days)} to go"]
    elsif starts_at.future? then [starts_at.to_date == Date.current ? "Today" : "Tomorrow", "get ready"]
    elsif starts_at.to_date == Date.current then ["Now", "have fun"]
    else ["Done", "hope it was fun"]
    end
  end
end
