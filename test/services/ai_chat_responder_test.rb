require "test_helper"

class AiChatResponderTest < ActiveSupport::TestCase
  # Only builds the system prompt: no AI call is made.
  test "the system prompt contains the event dates and participant details" do
    travel_to Date.new(2027, 1, 1)
    event = create_event
    participant = event.participants.create!(name: "Sam", budget: 30, preferred_location: "Lisbon")
    participant.availabilities.create!(available_on: Date.new(2027, 1, 12))

    prompt = AiChatResponder.new(AiChat.create!(event: event)).send(:system_prompt)

    assert_includes prompt, "Possible dates: Sun, 10 Jan 2027 to Wed, 20 Jan 2027"
    assert_includes prompt, "Scheduled for: not scheduled yet"
    assert_includes prompt, "preferred location: Lisbon"
    assert_includes prompt, "available on: Tue, 12 Jan 2027"
  end

  test "the prompt asks for the message's language and real venues only" do
    prompt = AiChatResponder.new(AiChat.create!(event: create_event)).send(:system_prompt)

    assert_includes prompt, "Reply in the language the [User message] is written in"
    assert_includes prompt, "Never invent venue names."
  end

  test "with no guest locations, a city named in the chat counts; a known location is used as is" do
    event = create_event
    chat = AiChat.create!(event: event)
    question = chat.ai_messages.create!(role: "user", content: "3 ideas in Madrid")
    responder = AiChatResponder.new(chat)

    assert_includes responder.send(:question_with_live_data, question),
                    "Location: unknown – if the user named a city or area in this chat, use that"
    assert_includes responder.send(:system_prompt), "the user hasn't named a city or area in\nthis chat"

    event.participants.create!(name: "Sam", preferred_location: "Lisbon")
    responder = AiChatResponder.new(chat.reload)
    assert_includes responder.send(:question_with_live_data, question), "Location: Lisbon (preferred by 1)"
  end

  test "date questions don't force activity cards, activity requests do" do
    responder = AiChatResponder.new(AiChat.create!(event: create_event))

    assert_not responder.send(:wants_activity_cards?, "Which date fits most people?")
    assert_not responder.send(:wants_activity_cards?, "Can you suggest a day?")
    assert responder.send(:wants_activity_cards?, "Suggest some activities for us")
    assert responder.send(:wants_activity_cards?, "Which activities could we do on Saturday?")
  end

  test "asking which ideas fit lists the existing ones; asking for suggestions that fit doesn't" do
    responder = AiChatResponder.new(AiChat.new(event: create_event))

    assert responder.send(:asks_what_fits?, "Which of our activities fit the budget?")
    assert responder.send(:asks_what_fits?, "Which ideas can everyone afford?")
    assert_not responder.send(:asks_what_fits?, "Suggest 3 activities that fit everyone's budget")
    assert_not responder.send(:asks_what_fits?, "Recommend something that fits our budget")
  end

  test "model and thinking effort come from config vars; only gpt-4 models get a temperature" do
    responder = AiChatResponder.new(AiChat.create!(event: create_event))
    assert_equal "gpt-5.6-terra", AiChatResponder.model

    llm = responder.send(:tuned, RubyLLM.chat(model: AiChatResponder.model))
    assert_nil llm.instance_variable_get(:@temperature)
    assert_equal :none, llm.instance_variable_get(:@thinking).effort

    with_env("SIDEKICK_MODEL" => "gpt-4o-mini") do
      llm = responder.send(:tuned, RubyLLM.chat(model: AiChatResponder.model))
      assert_in_delta 0.9, llm.instance_variable_get(:@temperature)
    end
  end

  private

  def with_env(values)
    old = values.keys.index_with { |key| ENV[key] }
    values.each { |key, value| ENV[key] = value }
    yield
  ensure
    old.each { |key, value| ENV[key] = value }
  end
end
