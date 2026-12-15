# The final plan as an iCalendar (.ics) file, for Apple, Google and Outlook calendars.
class EventCalendarFile
  TIME_FORMAT = "%Y%m%dT%H%M%S".freeze

  def initialize(event)
    @event = event
    @activity = event.selected_activity
  end

  def to_s
    lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//SideQuest//EN", "BEGIN:VEVENT",
             "UID:event-#{@event.id}@sidequest", # the same each time: a new download updates the entry
             "DTSTAMP:#{@event.updated_at.utc.strftime(TIME_FORMAT)}Z",
             # No time zone: 20:00 stays 20:00 in everyone's calendar.
             "DTSTART:#{@event.scheduled_at.strftime(TIME_FORMAT)}",
             "DURATION:PT2H", # we only ask for a start time
             "SUMMARY:#{escape("#{@activity.title} (#{@event.name})")}",
             ("DESCRIPTION:#{escape(@activity.description)}" if @activity.description.present?),
             ("LOCATION:#{escape(@activity.location)}" if @activity.location.present?),
             "END:VEVENT", "END:VCALENDAR"]

    lines.compact.map { |line| "#{fold(line)}\r\n" }.join
  end

  private

  def escape(text)
    text.gsub(/[;,\\]/) { |char| "\\#{char}" }.gsub(/\r\n|\r|\n/, "\\n")
  end

  # Lines may be 75 bytes at most; longer ones continue after a line break and a space.
  def fold(line)
    parts = [+""]
    line.each_char do |char|
      parts << +" " if parts.last.bytesize + char.bytesize > 75
      parts.last << char
    end
    parts.join("\r\n")
  end
end
