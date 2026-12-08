abort "Development seeds only" unless Rails.env.development?

puts "Creating organizer..."

user = User.find_or_create_by!(email: "organizer@example.com") do |u|
  u.name = "Manuel"
  u.password = "password123"
end

puts "Creating group..."

group = user.groups.find_or_create_by!(
  name: "Weekend Crew"
)

puts "Creating event..."

event = group.events.find_or_create_by!(name: "Weekend Outing") do |e|
  e.description = "Let's organize something for the weekend!"
  e.earliest_date = Date.current + 3.days
  e.latest_date = Date.current + 10.days
end

puts "Creating participants..."

participant_data = [
  {
    user: user,
    name: "Manuel",
    preferences: "Bowling, cinema",
    budget: 25
  },
  {
    user: nil,
    name: "João",
    preferences: "Bowling, board games",
    budget: 20
  },
  {
    user: nil,
    name: "Maria",
    preferences: "Cinema, restaurants",
    budget: 30
  },
  {
    user: nil,
    name: "Pedro",
    preferences: "Escape rooms, bowling",
    budget: 25
  }
]

participant_data.each_with_index do |attributes, index|
  participant = event.participants.find_or_create_by!(
    name: attributes[:name]
  ) do |p|
    p.assign_attributes(attributes)
    p.preferred_location = "Lisbon"
    p.submitted_at = Time.current unless index == 3
  end

  next if index == 3

  participant.availabilities.find_or_create_by!(
    available_on: event.earliest_date
  )

  participant.availabilities.find_or_create_by!(
    available_on: event.earliest_date + index.days
  )
end

puts "Creating activities..."

event.activities.find_or_create_by!(title: "Bowling") do |activity|
  activity.description = "An afternoon of bowling."
  activity.location = "Lisbon"
  activity.price = 15
  activity.published = true
end

event.activities.find_or_create_by!(title: "Cinema") do |activity|
  activity.description = "Watch a movie together."
  activity.location = "Lisbon"
  activity.price = 12
end

puts "Creating AI chat..."

AiChat.find_or_create_by!(event: event)

puts "Done!"
