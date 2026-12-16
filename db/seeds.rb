# Development data: the demo dataset (db/seeds/demo_data.rb) for test@example.com, plus a
# second organizer for authorization testing. Rerunning rebuilds test@example.com's groups.
# The demo account on Heroku uses `bin/rails demo:reset` instead (lib/tasks/demo.rake).
abort "Development seeds only" unless Rails.env.development?

require_relative "seeds/demo_data"

# Run place lookups (#106) right away: background jobs would stop when this command ends.
ActiveJob::Base.queue_adapter = :inline

puts "Building the demo data for test@example.com..."
user = User.find_or_create_by!(email: "test@example.com") do |u|
  u.name = "SideQuest"
  u.password = "password"
end
demo = DemoData.reset!(user)

puts "Creating a second organizer (organizer@example.com)..."
other = User.find_or_create_by!(email: "organizer@example.com") do |u|
  u.name = "Other Organizer"
  u.password = "password"
end
other.groups.find_or_create_by!(name: "Someone else's group") do |group|
  group.events.build(name: "Not your event", earliest_date: Date.current + 5, latest_date: Date.current + 12)
end

puts "Done! Sign in as test@example.com / password."
puts "Live demo event: #{demo.live_event.name} (still to answer: " \
     "#{demo.live_event.participants.where(submitted_at: nil).pluck(:name).join(', ')})"
