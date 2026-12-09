class AiChatResponder
  MODEL = "gpt-4o-mini"

  def initialize(ai_chat)
    @ai_chat = ai_chat
    @event = ai_chat.event
  end

  # Returns the assistant's reply as a string
  def reply_to(user_message)
    llm = RubyLLM.chat(model: MODEL).with_instructions(system_prompt)

    # Replay earlier messages so the AI remembers the conversation
    @ai_chat.ai_messages.where.not(id: user_message.id).each do |msg|
      llm.add_message(role: msg.role.to_sym, content: msg.content)
    end

    llm.ask(user_message.content).content
  end

  private

  def system_prompt
    <<~PROMPT
      You are Sidekick, a helpful assistant for planning a group event.
      Be concise and practical. Base suggestions on the participants' preferences,
      budgets, preferred locations and availabilities. Use short lists where helpful.
      When suggesting a date, pick one inside the event's date range on which
      as many participants as possible are available.
      Answer in the user's language.

      EVENT
      Name: #{@event.name}
      Description: #{@event.description.presence || 'none'}
      Status: #{@event.status}
      Possible dates: #{format_date(@event.earliest_date)} to #{format_date(@event.latest_date)}
      Scheduled for: #{@event.scheduled_at ? @event.scheduled_at.strftime('%A, %d %B %Y, %H:%M') : 'not scheduled yet'}
      Selected activity: #{selected_activity_title || 'none yet'}

      PARTICIPANTS
      #{participants_text}

      ACTIVITIES ALREADY SUGGESTED
      #{activities_text}
    PROMPT
  end

  def participants_text
    participants = @event.participants.includes(:availabilities)
    return "None yet." if participants.empty?

    participants.map do |p|
      dates = p.availabilities.map(&:available_on).sort.map { |d| format_date(d) }.join(", ")

      "- #{p.name} " \
        "| preferences: #{p.preferences.presence || 'unknown'} " \
        "| budget: #{p.budget ? "#{p.budget.to_f} €" : 'unknown'} " \
        "| preferred location: #{p.preferred_location.presence || 'unknown'} " \
        "| available on: #{dates.presence || 'unknown'}"
    end.join("\n")
  end

  def activities_text
    activities = @event.activities
    return "None yet." if activities.empty?

    activities.map do |a|
      "- #{a.title} " \
        "(location: #{a.location.presence || 'unknown'}, " \
        "price: #{a.price ? "#{a.price.to_f} €" : 'unknown'})" \
        "#{": #{a.description}" if a.description.present?}"
    end.join("\n")
  end

  def selected_activity_title
    return nil unless @event.selected_activity_id

    Activity.find_by(id: @event.selected_activity_id)&.title
  end

  def format_date(date)
    date&.strftime("%a, %d %b %Y")
  end
end
