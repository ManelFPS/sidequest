class AiChatResponder
  MODEL = "gpt-4o-mini"

  def initialize(ai_chat)
    @ai_chat = ai_chat
    @event = ai_chat.event
  end

  # Returns the assistant's reply as a string
  def reply_to(user_message)
    llm = RubyLLM.chat(model: MODEL)
                 .with_instructions(system_prompt)
                 .with_tools(AddActivityTool.new(@event))

    # Replay earlier messages so the AI remembers the conversation
    @ai_chat.ai_messages.where("id < ?", user_message.id).last(20).each do |msg|
      llm.add_message(role: msg.role.to_sym, content: msg.content)
    end

    llm.ask(question_with_live_data(user_message)).content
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

      ADDING ACTIVITIES
      You have a tool that adds activities to the event.
      Only use it when the user asks you to add, save or create activities
      (e.g. "add them", "save these", "yes, add them").
      When you only suggest activities, end with a short question like
      "Should I add these to the event?".
      After adding, briefly confirm which activities you added.
      Never add an activity that is already in the current activities list.
      Each activity must be one concrete thing to do, ideally with a real venue
      near the participants' preferred locations (e.g. "Picnic at Parque Eduardo VII"),
      never a category or a list of options.
      Keep titles short and don't put examples in parentheses.
      Always give a realistic price per person in euros.
      Use a price of 0 only if the activity is really free.

      EVENT
      Name: #{@event.name}
      Description: #{@event.description.presence || 'none'}
      Status: #{@event.status}
      Possible dates: #{format_date(@event.earliest_date)} to #{format_date(@event.latest_date)}
      Scheduled for: #{@event.scheduled_at ? @event.scheduled_at.strftime('%A, %d %B %Y, %H:%M') : 'not scheduled yet'}
      Selected activity: #{selected_activity_title || 'none yet'}

      PARTICIPANTS
      #{participants_text}

      CURRENT ACTIVITIES (live from the database, #{@event.activities.count} in total)
      The organizer can add, edit or delete activities manually at any time.
      This list is always correct. If it differs from anything said earlier
      in the conversation, this list wins. Never mention activities that are
      not in this list.
      #{activities_text}
    PROMPT
  end

  def question_with_live_data(user_message)
    <<~MSG
      [Live event data – replaces anything said earlier in this conversation]
      Activities right now (#{@event.activities.count}):
      #{activities_text}

      [User message]
      #{user_message.content}
    MSG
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
