module ParticipantsHelper
  # The ready-written invitation that the WhatsApp and Email buttons open with.
  def invite_message(participant)
    event = participant.event
    intro =
      if event.final_plan?
        "the plan for #{event.name} is final! See it here:"
      else
        "you're invited to #{event.name}! Share your dates and preferences here:"
      end

    "Hi #{participant.name}, #{intro}\n#{guest_invitation_url(token: participant.token)}"
  end

  # A reminder for someone the group is waiting for (Event#waiting_on), with their own link.
  # Worded so it also works as a first message (copied guests haven't had their link yet).
  # One message per person: a group message would show everyone's personal links.
  def nudge_message(participant, todos)
    tasks = todos.map { |todo| todo == :answer ? "add your dates & preferences" : "vote in \"#{todo.question}\"" }

    "Hi #{participant.name}, for #{participant.event.name}: please #{tasks.to_sentence}. " \
      "Your personal link:\n#{guest_invitation_url(token: participant.token)}"
  end

  # What's still missing, short, for the "Still waiting for" list.
  def waiting_todo_labels(todos)
    todos.map { |todo| todo == :answer ? "dates & preferences" : "vote: #{todo.question}" }.join(" · ")
  end

  # Opens WhatsApp (app or web), where the organizer picks the contact.
  def whatsapp_invite_url(participant, message = invite_message(participant))
    "https://wa.me/?text=#{ERB::Util.url_encode(message)}"
  end

  # Opens the email app with everything but the address filled in.
  def email_invite_url(participant, message = invite_message(participant),
                       subject: "Invitation: #{participant.event.name}")
    body = message.gsub("\n", "\r\n") # line breaks in mailto: links are CRLF

    "mailto:?subject=#{ERB::Util.url_encode(subject)}&body=#{ERB::Util.url_encode(body)}"
  end
end
