module PagesHelper
  # Home's greeting, by the server's clock (UTC, the same as Lisbon in winter).
  def home_greeting(time = Time.current)
    case time.hour
    when 5...12 then "Good morning"
    when 12...18 then "Good afternoon"
    else "Good evening"
    end
  end

  # Where Home's "Create a SideQuest" leads: a quest always belongs to a group, so the first
  # group comes first; with one group, straight to its new quest form; with more, pick one.
  def create_sidequest_path(groups)
    case groups.size
    when 0 then new_group_path
    when 1 then new_group_event_path(groups.first)
    else groups_path
    end
  end

  # The coloured band on top of an upcoming quest card: the chosen idea's icon tile once the
  # plan is final, a violet calendar while the group is still planning.
  def quest_card_band(event)
    activity = event.selected_activity
    return activity_icon_tile(activity.category, size: :band) if event.final_plan? && activity

    tag.span render("shared/icons/calendar"), class: "icon-tile icon-tile--violet icon-tile--band",
                                              title: "Still planning"
  end

  # The date line of an upcoming quest card: the plan's day and time, or the planning window.
  def quest_card_when(event)
    if event.final_plan? && event.scheduled_at
      event.scheduled_at.strftime("%a, %-d %b · %H:%M")
    elsif event.earliest_date.month == event.latest_date.month
      "#{event.earliest_date.day} – #{event.latest_date.strftime('%-d %b')}"
    else
      "#{event.earliest_date.strftime('%-d %b')} – #{event.latest_date.strftime('%-d %b')}"
    end
  end
end
