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

  # Opens WhatsApp (app or web), where the organizer picks the contact.
  def whatsapp_invite_url(participant)
    "https://wa.me/?text=#{ERB::Util.url_encode(invite_message(participant))}"
  end

  # Opens the email app with everything but the address filled in.
  def email_invite_url(participant)
    subject = "Invitation: #{participant.event.name}"
    body = invite_message(participant).gsub("\n", "\r\n") # line breaks in mailto: links are CRLF

    "mailto:?subject=#{ERB::Util.url_encode(subject)}&body=#{ERB::Util.url_encode(body)}"
  end
end
