# Rebuilds the demo account's data on Heroku (same dataset as the development seeds):
#   heroku run "DEMO_EMAIL=... DEMO_NAME=... DEMO_HOST=https://... bin/rails demo:reset" -a sidequest2390
# Optional: DEMO_NAME (shown on Home and in the sidebar), DEMO_HOST (prints full invite links).
# Only touches the account with DEMO_EMAIL (created if missing): its groups are deleted and rebuilt.
# Password: don't put it on the command line (Heroku logs every command it runs). A new account
# gets a generated one, printed once; an existing account keeps its password. DEMO_PASSWORD
# still works (e.g. locally) and then sets it.
namespace :demo do
  desc "Rebuild the demo account's groups and events (DEMO_EMAIL; optional DEMO_NAME, DEMO_HOST)"
  task reset: :environment do
    email = ENV["DEMO_EMAIL"].presence or abort "Set DEMO_EMAIL."

    require Rails.root.join("db/seeds/demo_data").to_s
    # Run place lookups (#106) right away: background jobs would stop when this command ends.
    ActiveJob::Base.queue_adapter = :inline

    user = User.find_or_initialize_by(email: email)
    password = ENV["DEMO_PASSWORD"].presence || (SecureRandom.base58(20) if user.new_record?)
    user.password = password if password
    user.update!(name: ENV["DEMO_NAME"].presence || user.name.presence || email.split("@").first)
    demo = DemoData.reset!(user)

    host = ENV["DEMO_HOST"].to_s.chomp("/")
    puts "Demo data rebuilt for #{email}: #{user.groups.count} groups, #{user.events.count} events."
    if password && ENV["DEMO_PASSWORD"].blank?
      puts "New account. Password (save it now, it isn't shown again): #{password}"
    end
    puts "Live event \"#{demo.live_event.name}\" invite links:"
    demo.live_event.participants.order(:created_at).each do |participant|
      status = participant.submitted? ? "answered" : "TO ANSWER LIVE"
      name = participant.user_id ? "#{participant.name} (you)" : participant.name
      puts "  #{name.ljust(12)} #{status.ljust(15)} #{host}/invite/#{participant.token}"
    end
  end
end
