module ParticipantTestData
  def create_organizer(email: "organizer@example.com")
    User.create!(email: email, password: "password123", name: "Organizer")
  end

  def create_event(user: create_organizer)
    group = Group.create!(user: user, name: "Friends")
    Event.create!(group: group, name: "Weekend trip",
                  earliest_date: Date.new(2027, 1, 10), latest_date: Date.new(2027, 1, 20))
  end
end
