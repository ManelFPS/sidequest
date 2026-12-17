class AiChatResponder
  # Model and thinking effort can be changed on Heroku without a deploy:
  # heroku config:set SIDEKICK_MODEL=gpt-5.4-mini (tested 15 Dec: terra = best ideas, ~7 s; 5.4-mini = 2–4 s)
  DEFAULT_MODEL = "gpt-5.6-terra"
  DEFAULT_EFFORT = "none" # terra thinking "low" took 13–24 s for ideas, "none" ~7 s with the same quality
  HISTORY_LIMIT = 20
  # Messages that ask for activities → force the suggestion cards
  ACTIVITY_REQUEST = /\bactivit|\brecommend|\bsuggest|\bideas?\b|what (can|could|should) we do|aktivit|vorschl|empfehl/i
  # Questions about dates or times → never force cards (unless they also mention activities)
  DATE_QUESTION = /\b(dates?|days?|when|times?|weekend|schedule)\b|datum|wann/i
  # A reply that confirms what SideKick asked (needed before anything is removed)
  CONFIRMATION = /\A\s*(yes|yeah|yep|sure|ok(ay)?|confirm(ed)?|go ahead|do it|sim|ja)\b/i
  # Messages that ask to add or remove something → let the AI use those tools instead
  ADD_REQUEST = /\badd\b|\bremove\b|\bdelete\b|hinzuf|entfern|lösch/i
  # Messages asking which activities fit the budget → show ALL fitting activities
  FIT_REQUEST = /\b(fit|fits|afford|affordable)\b|within (the |our )?budget|passen|leisten/i
  # …unless they ask for new suggestions ("Suggest 3 activities that fit everyone's budget",
  # the first quick question): then only the new cards, not the ideas already in the event.
  SUGGEST_REQUEST = /\b(suggest|recommend|propose|find|give me)\b|vorschlag|empfiehl/i
  # Messages asking for more/new ideas → the tool refuses repeats
  MORE_REQUEST = /\b(more|new|other|another|different|else)\b|mehr|neue|andere/i
  # Messages asking about the budget → the answer always names the lowest budget
  BUDGET_QUESTION = /budget|afford|leisten/i
  # Shown when the AI writes no text of its own
  FALLBACK_INTRO = "Here are some ideas:"

  attr_reader :suggestions

  def initialize(ai_chat)
    @ai_chat = ai_chat
    @event = ai_chat.event
    @suggestions = []
  end

  # Returns the assistant's reply as a string.
  # After calling it, #suggestions holds the activity cards.
  def reply_to(user_message)
    new_only = wants_new_ideas?(user_message.content)
    suggest_tool = SuggestActivityTool.new(
      @event,
      already_suggested: previous_suggestions.map { |s| s["title"] },
      new_only: new_only
    )

    remove_tool = RemoveActivityTool.new(
      @event,
      confirmed: user_message.content.to_s.match?(CONFIRMATION),
      previous_reply: previous_reply(user_message)
    )

    llm = tuned(RubyLLM.chat(model: self.class.model))
          .with_instructions(system_prompt)
          .with_tools(AddActivityTool.new(@event), suggest_tool, remove_tool)

    # Guarantee 1: make a tool call mandatory when the user asks for activities and the location is known
    if wants_activity_cards?(user_message.content) && event_location_text != "unknown"
      llm = llm.with_tool_options(choice: :required)
    end

    # Replay only messages from BEFORE this question – exactly as they were written
    @ai_chat.ai_messages.where("id < ?", user_message.id).last(HISTORY_LIMIT).each do |msg|
      llm.add_message(role: msg.role.to_sym, content: msg.content)
    end

    reply = llm.ask(question_with_live_data(user_message)).content

    # Guarantee 2: if the AI wrote a text list anyway, turn known activities into cards
    @suggestions = suggest_tool.suggestions
    @suggestions = cards_from_text(reply) if @suggestions.empty? && !new_only

    # Guarantee 3: "which activities fit?" → always show every activity within the limit
    @suggestions = with_all_fitting_activities(@suggestions) if asks_what_fits?(user_message.content) && !new_only

    text = clean_reply(reply)
    with_budget_answer(text, user_message.content)
  end

  def self.model
    ENV.fetch("SIDEKICK_MODEL", DEFAULT_MODEL)
  end

  def self.effort
    ENV.fetch("SIDEKICK_EFFORT", DEFAULT_EFFORT)
  end

  private

  # gpt-4 models take a temperature; newer (reasoning) models refuse it and take a thinking effort instead.
  def tuned(llm)
    if self.class.model.start_with?("gpt-4")
      llm.with_temperature(0.9)
    else
      llm.with_thinking(effort: self.class.effort.to_sym)
    end
  end

  # SideKick's answer just before this message: a removal is only done for activities it named there.
  def previous_reply(user_message)
    @ai_chat.ai_messages.where("id < ?", user_message.id).where(role: "assistant").last&.content.to_s
  end

  def system_prompt
    <<~PROMPT
      You are Sidekick, a helpful assistant for planning a group event.
      Be concise and practical. Base suggestions on the participants' preferences,
      budgets, preferred locations and availabilities. Short lists are fine for
      dates, budgets or preferences – but activities are always shown as cards.
      When suggesting a date, pick one inside the event's date range on which
      as many participants as possible are available.
      Reply in the language the [User message] is written in
      (English unless it is clearly another language).
      In your replies, use the app's words: the event is a "quest",
      activities are "ideas" and participants are "guests" (lowercase in sentences).

      RECOMMENDING AND ADDING ACTIVITIES
      You have three tools: suggestion, add and remove (see REMOVING ACTIVITIES below).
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
      Never add an activity that is already in the current activities list.
      If you mention an existing activity, show it with the suggestion tool too –
      its card is automatically shown as already added.
      Each activity must be one concrete thing to do, ideally with a real venue
      in the event's location (see LOCATION below), never a category or a list of options.
      Only name a specific venue if you are sure it exists and offers this activity
      (e.g. Game Over Lisboa for escape rooms). If you are not sure, describe the
      activity without a venue name (e.g. "Board game café in Lisbon").
      Never invent venue names.
      Keep titles short and don't put examples in parentheses.
      Always give a realistic price per person in #{@event.currency} (#{@event.currency_symbol}).
      Use a price of 0 only if the activity is really free.

      REMOVING ACTIVITIES
      You have a tool that removes an activity from the event.
      Removing always needs the user's confirmation first. The first time, the
      tool removes nothing and tells you what to ask: name each activity you
      would remove by its exact title and ask the user to reply "yes".
      Only when the user's next message confirms, call the tool again for
      exactly those activities.
      If the request is vague (e.g. "remove the expensive ones"), list the
      activities you would remove and ask the same way.
      Only confirm removals the tool reported as successful.

      EVENT
      Name: #{@event.name}
      Description: #{@event.description.presence || 'none'}
      Status: #{@event.status}
      Possible dates: #{format_date(@event.earliest_date)} to #{format_date(@event.latest_date)}
      Scheduled for: #{@event.scheduled_at ? @event.scheduled_at.strftime('%A, %d %B %Y, %H:%M') : 'not scheduled yet'}
      Selected activity: #{selected_activity_title || 'none yet'}

      LOCATION
      Where the group wants to do activities: #{location_for_ai}
      Only suggest venues in this location. If several places are listed,
      prefer the one most participants chose, or suggest options in each.
      If the location is "unknown" and the user hasn't named a city or area in
      this chat, ask which city or area the group is in before suggesting
      specific venues.

      PARTICIPANTS (#{@event.participants.count})
      #{participants_text}

      GROUP BUDGET
      #{budget_summary}
      The minimum budget is an UPPER LIMIT per person, not a target price.
      Give each activity its own realistic price for what it actually costs.
      #{price_guidance}
      Never suggest or add an activity that costs more than the limit.
      If the user asks for pricier ideas, you may describe them, but explain
      that they can't be added because not everyone could afford them.
      Never tell the group whose budget is the lowest.

      CURRENT ACTIVITIES (live from the database, #{@event.activities.count} in total)
      The organizer can add, edit or delete activities manually at any time.
      This list is always correct. If it differs from anything said earlier
      in the conversation, this list wins. Never claim an activity is part of
      the event unless it is in this list.
      #{activities_text}
    PROMPT
  end

  # Sent together with every question, so the AI always sees the latest data.
  # Only the AI sees this – the saved chat message stays as the user typed it.
  def question_with_live_data(user_message)
    <<~MSG
      [Live event data – replaces anything said earlier in this conversation]
      Group budget: #{budget_summary}
      Location: #{location_for_ai}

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
      Write at most one short intro sentence (e.g. "These activities fit
      everyone's budget:").
      Never write lines in square brackets like "[...]" in your answer.
      When recommending activities, show 3 different activities (unless the user
      asks for another number) – call the suggestion tool 3 times in the same
      response, not just once.
      When the user asks for MORE, NEW or OTHER recommendations, only suggest
      activities that are not in the activity list and not in the earlier
      suggestion cards above. Pick a clearly different TYPE than before
      (e.g. outdoor, food, nightlife, sport, workshop, day trip) and check the
      lists above before calling the tool, so it isn't refused.
      Prices: #{price_guidance}
      If the user asks about the budget, answer it first in the intro sentence
      (e.g. "The lowest budget in the group is #{min_budget_text}. These activities fit it:").
      Only suggest new activities within the group's minimum budget.
      "Fits the budget" means the price is AT MOST the price limit –
      cheaper and free activities fit too.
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
        "| budget: #{p.budget ? @event.format_money(p.budget) : 'unknown'} " \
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
        "price: #{a.price ? @event.format_money(a.price) : 'unknown'})" \
        "#{": #{a.description}" if a.description.present?}"
    end.join("\n")
  end

  # Where the group wants to meet: the event's own location if it has one,
  # otherwise the participants' preferred locations (most common first)
  def event_location_text
    @event_location_text ||= if @event.respond_to?(:location) && @event.location.present?
                               @event.location
                             else
                               locations = @event.participants.map(&:preferred_location).compact_blank.map(&:strip)
                               if locations.empty?
                                 "unknown"
                               else
                                 locations.tally
                                          .sort_by { |_location, count| -count }
                                          .map { |location, count| "#{location} (preferred by #{count})" }
                                          .join(", ")
                               end
                             end
  end

  # What the AI is told about the location. When nobody has given one, a city the organizer
  # names in the chat counts (otherwise "unknown" in the live data overrides the chat history).
  def location_for_ai
    return event_location_text unless event_location_text == "unknown"

    "unknown – if the user named a city or area in this chat, use that"
  end

  def budget_summary
    return "No budgets entered yet." unless min_budget

    budgets = @event.participants.map(&:budget).compact

    "Price limit per person: #{@event.format_money(min_budget)} (the lowest budget in the group). " \
      "Budgets range from #{@event.format_money(min_budget)} to #{@event.format_money(budgets.max)}. " \
      "#{budgets.size} of #{@event.participants.size} participants entered a budget."
  end

  # Price ranges based on the group's actual limit, so suggestions use the whole budget
  def price_guidance
    return "No budget limit known – suggest a mix of free, cheap and mid-priced activities." unless min_budget

    limit = min_budget.to_f
    cheap = (limit * 0.25).round
    mid = (limit * 0.6).round

    "The price limit is #{@event.format_money(limit.round)} per person. Use the whole range: " \
      "one budget option (#{@event.format_money(0)}–#{@event.format_money(cheap)}), " \
      "one mid-range option (#{@event.format_money(cheap)}–#{@event.format_money(mid)}) " \
      "and one premium option (#{@event.format_money(mid)}–#{@event.format_money(limit.round)}). " \
      "Don't keep all ideas cheap when the budget is high."
  end

  # Lowest budget in the group = price limit per person (nil if nobody entered one)
  def min_budget
    @min_budget ||= @event.participants.map(&:budget).compact.min
  end

  def min_budget_text
    min_budget ? @event.format_money(min_budget.round) : "not known yet"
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

    added_titles = @event.activities.pluck(:title).map(&:downcase)

    previous_suggestions.map do |s|
      status = added_titles.include?(s["title"].to_s.downcase) ? "added" : "not added"
      price = s["price"] ? @event.format_money(s["price"]) : "price unknown"
      "- #{s['title']} (#{s['location']}, #{price}, #{status})"
    end.join("\n")
  end

  # Safety net: remove copied "[Activities shown ...]" blocks from the AI's text
  def clean_reply(reply)
    reply.to_s.sub(/\[Activities shown to the user as cards:?\].*\z/m, "").strip.presence || FALLBACK_INTRO
  end

  def with_budget_answer(text, question)
    return text unless question.match?(BUDGET_QUESTION) && min_budget
    return text unless text == FALLBACK_INTRO # the AI wrote its own intro → trust it

    "The lowest budget in the group is #{min_budget_text}. These ideas fit it:"
  end

  def wants_activity_cards?(text)
    activity_words = /activit|aktivit|what (can|could|should) we do|\bideas?\b/i
    return false if text.match?(DATE_QUESTION) && !text.match?(activity_words)

    text.match?(ACTIVITY_REQUEST) && !text.match?(ADD_REQUEST)
  end

  def asks_what_fits?(text)
    text.match?(FIT_REQUEST) && text.match?(/activit|budget|aktivit|ideas?/i) && !text.match?(SUGGEST_REQUEST)
  end

  def wants_new_ideas?(text)
    text.match?(MORE_REQUEST) && !text.match?(ADD_REQUEST)
  end

  # Finds **bold** activity names in the AI's text and builds cards for the ones we know
  def cards_from_text(reply)
    titles = reply.to_s.scan(/\*\*(.+?)\*\*/).flatten.map(&:strip).uniq

    titles.filter_map do |title|
      key = title.downcase

      if (activity = @event.activities.find_by("LOWER(title) = ?", key))
        existing_activity_card(activity)
      elsif (earlier = previous_suggestions.find { |s| s["title"].to_s.downcase == key })
        earlier.merge("added" => false)
      end
    end
  end

  # Every existing activity within the price limit (cheapest first),
  # followed by the new ideas the AI suggested
  def with_all_fitting_activities(cards)
    fitting = @event.activities.order(Arel.sql("price ASC NULLS LAST"))
    fitting = fitting.where("price IS NULL OR price <= ?", min_budget) if min_budget

    new_ideas = cards.reject { |c| c["added"] }
    fitting.map { |a| existing_activity_card(a) } + new_ideas
  end

  def existing_activity_card(activity)
    {
      "title" => activity.title,
      "description" => activity.description,
      "location" => activity.location,
      "price" => activity.price&.to_f,
      "reasoning" => nil,
      "category" => activity.try(:category),
      "added" => true
    }
  end
end
