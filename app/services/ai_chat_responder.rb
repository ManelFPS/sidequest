class AiChatResponder
  MODEL = "gpt-4o-mini"
  HISTORY_LIMIT = 20
  # Messages that ask for activities → force the suggestion cards
  ACTIVITY_REQUEST = /activit|recommend|suggest|idea|fit|what (can|could|should) we do|aktivit|vorschl|empfehl/i
  # Messages that ask to add something → let the AI use the add tool instead
  ADD_REQUEST = /\badd\b|\bremove\b|\bdelete\b|hinzuf|entfern|lösch/i

  attr_reader :suggestions

  def initialize(ai_chat)
    @ai_chat = ai_chat
    @event = ai_chat.event
    @suggestions = []
  end

  # Returns the assistant's reply as a string.
  # After calling it, #suggestions holds the activity cards.
  def reply_to(user_message)
    suggest_tool = SuggestActivityTool.new(@event)

    llm = RubyLLM.chat(model: MODEL)
                 .with_instructions(system_prompt)
                 .with_temperature(0.9)
                 .with_tools(AddActivityTool.new(@event), suggest_tool, RemoveActivityTool.new(@event))

    # Guarantee 1: force the card tool when the user asks for activities
    llm = llm.with_tool_options(choice: :suggest_activity) if wants_activity_cards?(user_message.content)

    # Replay only messages from BEFORE this question – exactly as they were written
    @ai_chat.ai_messages.where("id < ?", user_message.id).last(HISTORY_LIMIT).each do |msg|
      llm.add_message(role: msg.role.to_sym, content: msg.content)
    end

    reply = llm.ask(question_with_live_data(user_message)).content

    # Guarantee 2: if the AI wrote a text list anyway, turn known activities into cards
    @suggestions = suggest_tool.suggestions
    @suggestions = cards_from_text(reply) if @suggestions.empty?

    clean_reply(reply)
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

      RECOMMENDING AND ADDING ACTIVITIES
      You have two tools:
      1. A suggestion tool: shows ONE recommended activity as a card with an "Add" button.
         Whenever you recommend activities, call it once for EACH recommendation.
         The cards show title, location, price, description and reasoning.
         So do NOT list the recommended activities in your text at all.
         Write only one short intro sentence (e.g. "Here are three ideas that fit
         everyone's budget:") and, if useful, one short closing sentence.
      2. An add tool: adds an activity directly to the event.
         Only use it when the user explicitly asks you to add something
         (e.g. "add a cooking class", "add them").
      Only confirm activities a tool reported as successful.
      If a tool returns an error, explain it briefly and suggest an alternative.
      Never suggest or add an activity that is already in the current activities list.
      Each activity must be one concrete thing to do, ideally with a real venue
      near the participants' preferred locations (e.g. "Picnic at Parque Eduardo VII"),
      never a category or a list of options.
      Keep titles short and don't put examples in parentheses.
      Always give a realistic price per person in euros.
      Use a price of 0 only if the activity is really free.

      REMOVING ACTIVITIES
      You have a tool that removes an activity from the event.
      If the user clearly names an activity to remove (e.g. "remove the bowling"),
      remove it and briefly confirm.
      If the request is vague (e.g. "remove the expensive ones"), first list which
      activities you would remove and ask for confirmation before removing anything.
      Only confirm removals the tool reported as successful.

      EVENT
      Name: #{@event.name}
      Description: #{@event.description.presence || 'none'}
      Status: #{@event.status}
      Possible dates: #{format_date(@event.earliest_date)} to #{format_date(@event.latest_date)}
      Scheduled for: #{@event.scheduled_at ? @event.scheduled_at.strftime('%A, %d %B %Y, %H:%M') : 'not scheduled yet'}
      Selected activity: #{selected_activity_title || 'none yet'}

      PARTICIPANTS (#{@event.participants.count})
      #{participants_text}

      GROUP BUDGET
      #{budget_summary}
      The minimum budget is an UPPER LIMIT per person, not a target price.
      Never set a price just because it equals the limit.
      Give each activity its own realistic price for what it actually costs
      (e.g. a park picnic ~5 €, a museum often 0–10 €, bowling ~10–15 €).
      Aim for a mix: some free or cheap ideas, some mid-range, and only
      occasionally something close to the limit.
      Never suggest or add an activity that costs more than the limit.
      If the user asks for pricier ideas, you may describe them, but explain
      that they can't be added because not everyone could afford them.
      Never tell the group whose budget is the lowest.

      CURRENT ACTIVITIES (live from the database, #{@event.activities.count} in total)
      The organizer can add, edit or delete activities manually at any time.
      This list is always correct. If it differs from anything said earlier
      in the conversation, this list wins. Never mention activities that are
      not in this list.
      #{activities_text}
    PROMPT
  end

  # Sent together with every question, so the AI always sees the latest data.
  # Only the AI sees this – the saved chat message stays as the user typed it.
  def question_with_live_data(user_message)
    <<~MSG
      [Live event data – replaces anything said earlier in this conversation]
      Group budget: #{budget_summary}

      Activities right now (#{@event.activities.count}):
      #{activities_text}

      Participants right now (#{@event.participants.count}):
      #{participants_text}

      Earlier suggestion cards in this chat (do NOT suggest these again):
      #{previous_suggestions_text}

      [Rules for this answer]
      Whenever you mention ANY activity – a new idea, an earlier suggestion or one
      already in the event – show it with the suggestion tool, one call per activity.
      Never write activities as text or as a list – only the tool creates the cards.
      Write at most one short intro sentence (e.g. "The lowest budget is 15 €.
      These activities fit it:").
      Never write lines in square brackets like "[...]" in your answer.
      When the user asks for MORE, NEW or OTHER recommendations, only suggest
      activities that are not in the activity list and not in the earlier
      suggestion cards above.
      Prices: the minimum budget is a maximum, not a target. Use realistic,
      varied prices – when recommending several activities, include at least
      one free or cheap option, and don't give them all the same price.
      Only suggest new activities within the group's minimum budget.
      If the user asks to add an activity directly, use the add tool.
      If the user asks to remove or delete an activity, use the remove tool.

      [User message]
      #{user_message.content}
    MSG
  end

  def participants_text
    participants = @event.participants.includes(:availabilities).order(:created_at)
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
    activities = @event.activities.order(:created_at)
    return "None yet." if activities.empty?

    activities.map do |a|
      "- #{a.title} " \
        "(location: #{a.location.presence || 'unknown'}, " \
        "price: #{a.price ? "#{a.price.to_f} €" : 'unknown'})" \
        "#{": #{a.description}" if a.description.present?}"
    end.join("\n")
  end

  def budget_summary
    budgets = @event.participants.map(&:budget).compact
    return "No budgets entered yet." if budgets.empty?

    "Price limit per person: #{budgets.min.to_f} € (the lowest budget in the group). " \
      "Budgets range from #{budgets.min.to_f} € to #{budgets.max.to_f} €. " \
      "#{budgets.size} of #{@event.participants.size} participants entered a budget."
  end

  def selected_activity_title
    return nil unless @event.selected_activity_id

    Activity.find_by(id: @event.selected_activity_id)&.title
  end

  def format_date(date)
    date&.strftime("%a, %d %b %Y")
  end

  # All suggestion cards from earlier AI answers in this chat
  def previous_suggestions
    @previous_suggestions ||= @ai_chat.ai_messages
                                      .where(role: "assistant")
                                      .flat_map(&:suggestions)
                                      .uniq { |s| s["title"].to_s.downcase }
  end

  def previous_suggestions_text
    return "None yet." if previous_suggestions.empty?

    previous_suggestions.map do |s|
      status = s["added"] ? "added" : "not added"
      "- #{s['title']} (#{s['location']}, #{s['price']} €, #{status})"
    end.join("\n")
  end

  # Safety net: remove copied "[Activities shown ...]" blocks from the AI's text
  def clean_reply(reply)
    reply.to_s.sub(/\[Activities shown to the user as cards:?\].*\z/m, "").strip.presence || "Here are some ideas:"
  end

  def wants_activity_cards?(text)
    text.match?(ACTIVITY_REQUEST) && !text.match?(ADD_REQUEST)
  end

  # Finds **bold** activity names in the AI's text and builds cards for the ones we know
  def cards_from_text(reply)
    titles = reply.to_s.scan(/\*\*(.+?)\*\*/).flatten.map(&:strip).uniq

    titles.filter_map do |title|
      key = title.downcase

      if (activity = @event.activities.find_by("LOWER(title) = ?", key))
        {
          "title" => activity.title,
          "description" => activity.description,
          "location" => activity.location,
          "price" => activity.price.to_f,
          "reasoning" => nil,
          "category" => activity.category,
          "added" => true
        }
      elsif (earlier = previous_suggestions.find { |s| s["title"].to_s.downcase == key })
        earlier.merge("added" => false)
      end
    end
  end
end
