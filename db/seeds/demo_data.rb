# Demo data for one organizer: 6 New York groups and 12 events at every stage, in dollars.
# The live demo is in "SideQuest Crew", with the team (Nicole, Duc, Mujtaba) as guests.
# Used by db/seeds.rb (development) and `bin/rails demo:reset` (the demo account on Heroku).
#
# Rerunnable: it first deletes the organizer's groups (and everything in them), then builds
# everything again through the normal models and validations. All dates are relative to
# today, so running it again the morning of the demo gives a fresh state.
#
# Past events can't be made directly (availability and "Make it final" refuse past dates),
# so they're planned in the future first and then moved back with move_into_past!.
class DemoData
  CITY = "New York".freeze

  attr_reader :live_event, :shown_event

  def self.reset!(user)
    new(user).reset!
  end

  def initialize(user)
    @user = user
    @today = Date.current
  end

  def reset!
    ActiveRecord::Base.transaction do
      @user.groups.destroy_all
      build_roommates
      build_cousins
      build_run_club
      build_meeple_and_mayhem
      build_book_snobs
      build_sidequest_crew # last: its live quest is the newest, so Home shows this group first
    end
    self
  end

  private

  # --- The groups ---------------------------------------------------------------------

  # The team's group: the live demo event (Nicole answers on the phone, then it's finalized on
  # stage) and the completed event that's shown. A new event created live in this group can
  # reuse the team with "Copy guests from…".
  def build_sidequest_crew
    crew = group("SideQuest Crew", "friends", "Four developers, one bootcamp, one app.")

    @live_event = event(crew, "We shipped it! 🎉", "SideQuest is live. Time to celebrate properly.",
                        from: 2, to: 16)
    duc = guest(@live_event, "Duc", budget: 50,
                likes: "Escape rooms, anything competitive, ramen after", days: [3, 4, 10])
    mujtaba = guest(@live_event, "Mujtaba", budget: 60,
                    likes: "Karaoke, street food, staying out late", days: [3, 10, 11])
    me = organizer_joins(@live_event, budget: 80, likes: "Puzzles, good food, no clubs please", days: [4, 10])
    guest(@live_event, "Nicole") # answers live, on the phone
    escape = idea(@live_event, "Escape room at The Escape Game", "The Escape Game", 45, "escape_room",
                  "60 minutes to break out together. We debug for a living, how hard can it be?",
                  booking_url: "https://theescapegame.com/nyc/")
    karaoke = idea(@live_event, "Private karaoke room at Sing Sing", "Sing Sing Karaoke, St. Marks Place", 30,
                   "karaoke", "A room of our own, a mic each, zero shame.")
    food = idea(@live_event, "Food crawl at Chelsea Market", "Chelsea Market", 25, "food",
                "Tacos, dumplings and dessert: everyone picks a stall.")
    activity_poll(@live_event, [escape, karaoke, food],
                  duc => [escape, karaoke], mujtaba => [karaoke, escape, food], me => [escape, food])
    date_poll(@live_event, [3, 4, 10],
              duc => [3, 4], mujtaba => [10, 3], me => [10, 4])

    @shown_event = past_event(crew, "Kickoff karaoke night", "Week one done. Let's sing about it.",
                              days_ago: 10) do |e|
      people = %w[Nicole Duc Mujtaba].map { |name| guest(e, name, budget: 40, likes: "Karaoke, dumplings") }
      people << organizer_joins(e, budget: 40, likes: "Karaoke")
      sing = idea(e, "Karaoke at Sing Sing", "Sing Sing Karaoke, St. Marks Place", 30, "karaoke",
                  "Two hours, one room, all the power ballads.")
      dumplings = idea(e, "Dumplings at Vanessa's", "Vanessa's Dumpling House, Lower East Side", 10, "food",
                       "Cheap, fast and very good.")
      activity_poll(e, [sing, dumplings], people[0] => [sing, dumplings], people[1] => [sing], people[2] => [sing])
      finalize(e, sing, day: 2, hour: 21)
      rsvp(people, %i[going going going going])
      lambda {
        rate(people, [[5, "Never letting anyone forget that duet."],
                      [4, "Great night. Next time we book the bigger room."],
                      [5, nil],
                      [4, "My voice is gone and I regret nothing."]])
      }
    end
  end

  def build_roommates
    flat = group("Roommates of Apt 5B", "dinner", "Bushwick flat: house dinners and too many plants.")

    dinner = event(flat, "Rooftop dinner before Lena moves out", "She's off to Berlin. We're not crying, you are.",
                   from: 3, to: 9)
    people = [guest(dinner, "Aisha", budget: 45, likes: "Vegetarian, hates early mornings, anything with live jazz"),
              guest(dinner, "Tomás", budget: 40, likes: "Tacos, mezcal, loud places"),
              guest(dinner, "Hana", budget: 50, likes: "Korean BBQ, rooftops, early nights"),
              guest(dinner, "Lena", budget: 60, likes: "Wherever, it's my goodbye!"),
              guest(dinner, "Kwame", budget: 35, likes: "Pizza, board games")]
    roof = idea(dinner, "Dinner at Westlight", "Westlight, Williamsburg", 55, "drinks",
                "Rooftop bar with the whole skyline.", booking_url: "https://www.westlightnyc.com/")
    idea(dinner, "Pizza at Roberta's", "Roberta's, Bushwick", 25, "food", "Around the corner, wood-fired and loud.")
    finalize(dinner, roof, day: 2, hour: 20)
    rsvp(people, [:going, :going, :maybe, :going, nil])

    past_event(flat, "Friendsgiving potluck", "Everyone brings one dish. Tomás brings two.", days_ago: 25) do |e|
      people = %w[Aisha Tomás Hana Lena].map { |name| guest(e, name, budget: 20, likes: "Home cooking") }
      potluck = idea(e, "Potluck on the roof", nil, 0, "food", "Folding tables, fairy lights, too much pie.")
      finalize(e, potluck, day: 1, hour: 18)
      rsvp(people, %i[going going going going])
      -> { rate(people, [[5, "Best Friendsgiving yet."], [5, nil], [4, "Someone has to bring less mac and cheese."]]) }
    end
  end

  def build_cousins
    family = group("Cousins & Co.", "family", "The cousins' chat, minus the 400 unread messages.")

    birthday = event(family, "Abuela Rosa's 80th", "A big dinner for a big birthday. Keep it a surprise!",
                     from: 7, to: 21)
    guest(birthday, "Marisol", budget: 100, likes: "Somewhere Abuela can hear herself think", days: [8, 14])
    guest(birthday, "Diego", budget: 90, likes: "Live music, a dance floor, Latin food", days: [8, 15])
    %w[Carla Andrés Sofi].each { |name| guest(birthday, name) } # still to answer: the Nudge box
    idea(birthday, "Dinner at Carmine's", "Carmine's, Upper West Side", 40, "food",
         "Family-style Italian, Abuela's favourite.")
    idea(birthday, "Harbor cruise with Circle Line", "Circle Line, Pier 83", 45, "trip",
         "See the Statue of Liberty from the water.")

    past_event(family, "Thanksgiving at Tía Carmen's", "Turkey, pernil and the usual arguments.", days_ago: 20) do |e|
      people = %w[Marisol Diego Carla Andrés].map { |name| guest(e, name, budget: 20, likes: "Pernil, flan") }
      dinner = idea(e, "Thanksgiving at Tía Carmen's", nil, 0, "food", "Bring a dish and a folding chair.")
      finalize(e, dinner, day: 1, hour: 16)
      rsvp(people, %i[going going going going])
      -> { rate(people, [[5, "Tía's flan should be illegal."], [5, nil]]) }
    end
  end

  def build_run_club
    runners = group("Prospect Park Run Club", "sports", "Sunday miles, then bagels. Mostly the bagels.")

    long_run = event(runners, "Long run + bagels", "10 miles, any pace, carbs guaranteed.", from: 4, to: 18)
    yuki = guest(long_run, "Yuki", budget: 25, likes: "Trail runs, oat milk lattes", days: [5, 12])
    ines = guest(long_run, "Inês", budget: 30, likes: "Hills, yoga, everything bagels", days: [5, 6])
    rafa = guest(long_run, "Rafa", budget: 35, likes: "Long and slow, lox and cream cheese", days: [12])
    guest(long_run, "Priyanka")
    loop_run = idea(long_run, "Two loops of Prospect Park", "Prospect Park, Grand Army Plaza entrance", 0,
                    "outdoors", "Meet at the arch, 6.7 miles of rolling hills.")
    bridge = idea(long_run, "Brooklyn Bridge sunrise run", "Brooklyn Bridge", 0, "outdoors",
                  "Over the bridge and back while the city wakes up.")
    bagels = idea(long_run, "Bagels at Ess-a-Bagel", "Ess-a-Bagel, Midtown East", 12, "food",
                  "The reward. Non-negotiable.", suggested_by: ines)
    activity_poll(long_run, [loop_run, bridge, bagels], yuki => [loop_run, bagels], rafa => [bagels, bridge, loop_run])

    lights = event(runners, "Holiday lights run in Dyker Heights", "Easy pace, headlamps, hot chocolate after.",
                   from: 2, to: 12)
    joggers = %w[Yuki Inês Rafa Priyanka].map { |name| guest(lights, name, budget: 20, likes: "Holiday lights") }
    dyker = idea(lights, "Dyker Heights Christmas lights", "Dyker Heights, Brooklyn", 0, "winter",
                 "The most over-the-top houses in the city.")
    finalize(lights, dyker, day: 4, hour: 19)
    rsvp(joggers, [:going, :going, :maybe, nil])
  end

  def build_meeple_and_mayhem
    games = group("Meeple & Mayhem", "games", "Strategy games, snacks and a little trash talk.")

    night = event(games, "Game night in January", "New year, new grudges.", from: 20, to: 40)
    guest(night, "Theo", budget: 20, likes: "Heavy euro games, no party games please", days: [21, 28])
    %w[Ava Finn].each { |name| guest(night, name) }
    idea(night, "Board games at The Uncommons", "The Uncommons, Greenwich Village", 10, "games",
         "Hundreds of games and good coffee.")
    idea(night, "Board games at Hex & Co.", "Hex & Co., Upper West Side", 10, "games", "Cozy café with a huge library.")

    past_event(games, "Catan grudge match", "Theo still owes everyone wood.", days_ago: 14) do |e|
      players = %w[Theo Ava Finn].map { |name| guest(e, name, budget: 15, likes: "Catan") }
      catan = idea(e, "Catan at The Uncommons", "The Uncommons, Greenwich Village", 10, "games", "Winner picks the next game.")
      finalize(e, catan, day: 1, hour: 19)
      rsvp(players, %i[going going going])
      nil
    end
  end

  def build_book_snobs
    books = group("The Book Snobs", "study", "One book a month. Opinions mandatory, finishing optional.")

    past_event(books, "Wine & 'Piranesi'", "Bring the book, your theory and a bottle.", days_ago: 30) do |e|
      people = %w[Noor Gabe Ottilie Sam Wren].map { |name| guest(e, name, budget: 30, likes: "Wine, slow evenings") }
      cafe = idea(e, "Housing Works Bookstore Café", "Housing Works Bookstore Café, SoHo", 20, "cafe",
                  "Books floor to ceiling, wine by the glass.")
      finalize(e, cafe, day: 1, hour: 19)
      rsvp(people, %i[going going going going not_going])
      -> { rate(people, [[5, "Best discussion we've had."], [5, nil], [4, "Nobody else had finished it."]]) }
    end

    event(books, "Book swap picnic in Central Park", "Bring two books, leave with two others.", from: 60, to: 75)
  end

  # --- Building blocks ----------------------------------------------------------------

  def group(name, picture, description)
    @user.groups.create!(name: name, picture: picture, description: description)
  end

  # Planning window: `from` to `to` days from today.
  def event(group, name, description, from:, to:)
    group.events.create!(name: name, description: description, currency: "USD",
                         earliest_date: @today + from, latest_date: @today + to)
  end

  # Without `days` the guest hasn't answered yet (no dates, budget or preferences).
  def guest(event, name, budget: nil, likes: nil, days: nil)
    answered = days || budget
    event.participants.create!(
      name: name,
      budget: (budget if answered),
      preferences: (likes if answered),
      preferred_location: (CITY if answered),
      submitted_at: (Time.current if answered),
      available_dates: Array(days).map { |offset| (@today + offset).iso8601 }.join(", ")
    )
  end

  # The organizer taking part, as "Join in" does (ParticipantsController#join): shows as "(you)".
  def organizer_joins(event, budget:, likes:, days: nil)
    event.participants.create!(
      user: @user, name: @user.name.presence || @user.email.split("@").first,
      budget: budget, preferences: likes, preferred_location: CITY, submitted_at: Time.current,
      available_dates: Array(days).map { |offset| (@today + offset).iso8601 }.join(", ")
    )
  end

  def idea(event, title, location, price, category, description, booking_url: nil, suggested_by: nil)
    event.activities.create!(
      title: title, description: description, price: price, category: category, booking_url: booking_url,
      location: location && "#{location}, #{CITY}",
      source: (suggested_by ? :guest : :manual), suggested_by: suggested_by
    )
  end

  # votes: { participant => [activity, ...] in their order of preference }
  def activity_poll(event, activities, votes)
    poll = event.polls.build(question: "Which plan do you like best?", kind: :activities)
    activities.each { |activity| poll.poll_options.build(activity: activity) }
    poll.save!
    votes.each do |participant, picks|
      options = picks.map { |activity| poll.poll_options.find_by!(activity: activity) }
      vote(poll, participant, options)
    end
  end

  # Options are evenings (19:00) `days` from today; votes: { participant => [day offset, ...] }
  def date_poll(event, days, votes)
    poll = event.polls.build(question: "Which evening works best?", kind: :dates)
    days.each { |offset| poll.poll_options.build(starts_at: evening(offset)) }
    poll.save!
    votes.each do |participant, picks|
      vote(poll, participant, picks.map { |offset| poll.poll_options.find_by!(starts_at: evening(offset)) })
    end
  end

  def vote(poll, participant, options)
    poll.poll_responses.create!(
      participant: participant,
      poll_choices_attributes: options.each_with_index.map { |option, i| { poll_option_id: option.id, rank: i + 1 } }
    )
  end

  # `day` = days after the planning window opens.
  def finalize(event, activity, day:, hour:, minute: 0)
    at = (event.earliest_date + day).in_time_zone.change(hour: hour, min: minute)
    event.update!(status: :finalized, selected_activity: activity, scheduled_at: at)
  end

  def rsvp(participants, replies)
    participants.zip(replies).each { |participant, reply| participant.update!(rsvp: reply) if reply }
  end

  # ratings: [[stars, comment], ...] for the first participants, in order
  def rate(participants, ratings)
    participants.zip(ratings).each do |participant, (stars, comment)|
      participant.update!(rating: stars, rating_comment: comment) if stars
    end
  end

  def evening(offset)
    (@today + offset).in_time_zone.change(hour: 19)
  end

  # Plans the event in the future (the block adds guests, ideas, finalizes, RSVPs), then moves
  # every date back so it happened `days_ago` days ago. The block may return a lambda that
  # adds ratings: those are only allowed once the event is completed.
  def past_event(group, name, description, days_ago:)
    event = event(group, name, description, from: 30, to: 40)
    after_completion = yield(event)
    move_into_past!(event, days_ago: days_ago)
    after_completion&.call
    event
  end

  # Skips validations on purpose (seed only): past dates are refused by the normal rules.
  def move_into_past!(event, days_ago:)
    shift = (event.scheduled_at.to_date - @today).to_i + days_ago
    event.update_columns(earliest_date: event.earliest_date - shift, latest_date: event.latest_date - shift,
                         scheduled_at: event.scheduled_at - shift.days, status: :completed,
                         created_at: event.created_at - shift.days) # older than the open quests on the group cards
    Availability.where(participant_id: event.participant_ids)
                .update_all(["available_on = available_on - ?::integer", shift])
    PollOption.where(poll_id: event.poll_ids).where.not(starts_at: nil)
              .update_all(["starts_at = starts_at - make_interval(days => ?::integer)", shift])
  end
end
