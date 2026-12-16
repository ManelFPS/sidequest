# Rebuilds the demo account's data on Heroku (same dataset as the development seeds):
#   heroku run "DEMO_EMAIL=... DEMO_PASSWORD=... bin/rails demo:reset" -a sidequest2390
# Optional: DEMO_NAME (shown on Home and in the sidebar), DEMO_HOST (prints full invite links).
# Only touches the account with DEMO_EMAIL (created if missing): its groups are deleted and rebuilt.
namespace :demo do
  desc "Rebuild the demo account's groups and events (DEMO_EMAIL, DEMO_PASSWORD)"
  task reset: :environment do
    email = ENV["DEMO_EMAIL"].presence or abort "Set DEMO_EMAIL and DEMO_PASSWORD."
    password = ENV["DEMO_PASSWORD"].presence or abort "Set DEMO_EMAIL and DEMO_PASSWORD."

    require Rails.root.join("db/seeds/demo_data").to_s
    # Run place lookups (#106) right away: background jobs would stop when this command ends.
    ActiveJob::Base.queue_adapter = :inline

    user = User.find_or_initialize_by(email: email)
    user.update!(password: password, name: ENV["DEMO_NAME"].presence || user.name.presence || email.split("@").first)
    demo = DemoData.reset!(user)

    host = ENV["DEMO_HOST"].to_s.chomp("/")
    puts "Demo data rebuilt for #{email}: #{user.groups.count} groups, #{user.events.count} events."
    puts "Live event \"#{demo.live_event.name}\" invite links:"
    demo.live_event.participants.order(:created_at).each do |participant|
      status = participant.submitted? ? "answered" : "TO ANSWER LIVE"
      puts "  #{participant.name.ljust(8)} #{status.ljust(15)} #{host}/invite/#{participant.token}"
    end
  end
end
