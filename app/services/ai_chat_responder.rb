# app/services/ai_chat_responder.rb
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
      You are a helpful assistant for planning a group event.
      Be concise and practical. Base suggestions on the participants' preferences,
      budgets and availabilities. Answer in the user's language.

      EVENT
      Name: #{@event.name}
      Description: #{@event.description}
      Status: #{@event.status}
      Possible dates: #{@event.earliest_date} to #{@event.latest_date}
      Final date: #{@event.scheduled_at || 'not chosen yet'}

      PARTICIPANTS
      #{participants_text}

      ACTIVITIES ALREADY SUGGESTED
      #{activities_text}
    PROMPT
  end

  def participants_text
    @event.participants.includes(:availabilities).map do |p|
      dates = p.availabilities.map(&:available_on).join(", ")
      "- #{p.name} | preferences: #{p.preferences} | budget: #{p.budget} " \
        "| preferred location: #{p.preferred_location.presence || 'unknown'} " \
        "| available: #{dates.presence || 'unknown'}"
    end.join("\n").presence || "None yet."
  end

  def activities_text
    @event.activities.map do |a|
      "- #{a.title} (#{a.location}, #{a.price}): #{a.description}"
    end.join("\n").presence || "None yet."
  end
end
