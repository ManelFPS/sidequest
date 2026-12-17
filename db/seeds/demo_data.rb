# Demo data for one organizer: 6 New York groups and 12 events at every stage, in dollars.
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
      build_nyc_crew
      build_college_friends
      build_work_lunch_club
      build_family
      build_climbing_buddies
      build_board_game_nights
    end
    self
  end

  private

  # --- The groups ---------------------------------------------------------------------

  # The live demo event (finalized on stage) and the completed event that's shown.
  def build_nyc_crew
    crew = group("NYC Crew", "city", "Friends from the city: dinners, games and weekend plans.")

    @live_event = event(crew, "Holiday hangout", "One last get-together before the new year!",
                        from: 2, to: 16)
    alex = guest(@live_event, "Alex", budget: 60, likes: "Bowling, escape rooms, burgers", days: [3, 4, 10])
    jordan = guest(@live_event, "Jordan", budget: 50, likes: "Food markets, comedy, live music", days: [3, 10, 11])
    sam = guest(@live_event, "Sam", budget: 80, likes: "Museums, long walks, board games", days: [4, 10])
    guest(@live_event, "Priya") # answers live, on the phone
    walk = idea(@live_event, "Walk the High Line", "High Line", 0, "outdoors",
                "Stroll the old elevated railway from Chelsea to Hudson Yards.")
    food = idea(@live_event, "Food crawl at Chelsea Market", "Chelsea Market", 25, "food",
                "Tacos, dumplings and dessert: everyone picks a stall.")
    escape = idea(@live_event, "Escape room at The Escape Game", "The Escape Game", 45, "escape_room",
                  "60 minutes to solve the room together.", booking_url: "https://theescapegame.com/nyc/")
    activity_poll(@live_event, [escape, food, walk],
                  alex => [escape, food], jordan => [food, escape, walk], sam => [escape, walk])
    date_poll(@live_event, [3, 4, 10],
              alex => [3, 4], jordan => [10, 3], sam => [10, 4])

    @shown_event = past_event(crew, "Comedy night", "Laughs downtown, then late-night slices.", days_ago: 10) do |e|
      people = %w[Alex Jordan Sam Priya Chris].map { |name| guest(e, name, budget: 40, likes: "Comedy, pizza") }
      show = idea(e, "Late show at the Comedy Cellar", "Comedy Cellar", 25, "comedy",
                  "The famous basement club in Greenwich Village.")
      pizza = idea(e, "Slices at Joe's Pizza", "Joe's Pizza, Greenwich Village", 5, "food", "Classic New York slices.")
      activity_poll(e, [show, pizza], people[0] => [show, pizza], people[1] => [show], people[2] => [pizza, show])
      finalize(e, show, day: 2, hour: 21)
      rsvp(people, %i[going going going going maybe])
      lambda {
        rate(people, [[5, "Best night out in ages, the last comic was unreal."],
                      [4, "Great show. Next time let's sit closer to the stage."],
                      [5, nil],
                      [4, "Loved it! The pizza after was the best part."]])
      }
    end
  end

  def build_college_friends
    college = group("College Friends", "study", "The old dorm gang, together again.")

    past_event(college, "Reunion brunch", "Catching up over pancakes.", days_ago: 30) do |e|
      people = %w[Maya Leo Nina Omar Tess].map { |name| guest(e, name, budget: 45, likes: "Brunch, coffee") }
      brunch = idea(e, "Brunch at Jack's Wife Freda", "Jack's Wife Freda, SoHo", 35, "cafe",
                    "Shakshuka and rosewater waffles.")
      finalize(e, brunch, day: 1, hour: 11)
      rsvp(people, %i[going going going going not_going])
      -> { rate(people, [[5, "So good to see everyone again!"], [5, nil], [4, "Long wait for a table, worth it."]]) }
    end

    event(college, "Spring break trip", "Somewhere warm? Ideas welcome.", from: 60, to: 75)
  end

  def build_work_lunch_club
    work = group("Work Lunch Club", "work", "Monthly team lunches away from our desks.")

    lunch = event(work, "December team lunch", "Last lunch of the year: the company pays the drinks.", from: 3, to: 9)
    people = %w[Dana Raj Ellie Marcus Ken].map { |name| guest(lunch, name, budget: 40, likes: "Italian, tacos") }
    carmines = idea(lunch, "Family-style dinner at Carmine's", "Carmine's, Times Square", 35, "food",
                    "Huge Italian platters to share.", booking_url: "https://www.carminesnyc.com/")
    idea(lunch, "Tacos at Los Tacos No. 1", "Los Tacos No. 1, Chelsea Market", 15, "food", "Quick and loved by all.")
    finalize(lunch, carmines, day: 2, hour: 12, minute: 30)
    rsvp(people, [:going, :going, :maybe, :not_going, nil])

    past_event(work, "November team lunch", "Burgers in the park.", days_ago: 25) do |e|
      team = %w[Dana Raj Ellie].map { |name| guest(e, name, budget: 30, likes: "Burgers") }
      shack = idea(e, "Lunch at Shake Shack", "Shake Shack, Madison Square Park", 15, "food", "The original Shack.")
      finalize(e, shack, day: 1, hour: 12, minute: 30)
      rsvp(team, %i[going going going])
      -> { rate(team, [[4, "Quick and tasty."]]) }
    end
  end

  def build_family
    family = group("Family", "family", "Family plans and birthdays.")

    birthday = event(family, "Grandma's 80th birthday", "A big dinner for a big birthday!", from: 7, to: 21)
    guest(birthday, "Mom", budget: 100, likes: "Italian, somewhere quiet", days: [8, 14])
    guest(birthday, "Dad", budget: 100, likes: "Anything with a view", days: [8, 15])
    %w[Lucy Ben Sophie].each { |name| guest(birthday, name) } # still to answer: the Nudge box
    idea(birthday, "Dinner at Carmine's", "Carmine's, Upper West Side", 40, "food", "Grandma's favourite.")
    idea(birthday, "Harbor cruise with Circle Line", "Circle Line, Pier 83", 45, "trip",
         "See the Statue of Liberty from the water.")

    past_event(family, "Thanksgiving dinner", "Everyone brings one dish.", days_ago: 20) do |e|
      people = %w[Mom Dad Lucy Ben].map { |name| guest(e, name, budget: 20, likes: "Turkey, pie") }
      dinner = idea(e, "Thanksgiving at home", nil, 0, "food", "Turkey at Mom and Dad's.")
      finalize(e, dinner, day: 1, hour: 16)
      rsvp(people, %i[going going going going])
      -> { rate(people, [[5, "Best turkey yet!"], [5, nil]]) }
    end
  end

  def build_climbing_buddies
    climbing = group("Climbing Buddies", "sports", "Bouldering, hikes and anything outdoors.")

    bouldering = event(climbing, "Saturday bouldering", "Indoor or outdoor, as long as we climb.", from: 4, to: 18)
    kai = guest(bouldering, "Kai", budget: 40, likes: "Bouldering, hiking", days: [5, 12])
    zoe = guest(bouldering, "Zoe", budget: 45, likes: "Climbing, yoga", days: [5, 6])
    luis = guest(bouldering, "Luis", budget: 50, likes: "Hiking, trail running", days: [12])
    guest(bouldering, "Mia")
    gym = idea(bouldering, "Bouldering at Brooklyn Boulders", "Brooklyn Boulders, Gowanus", 35, "sports",
               "Day pass plus shoe rental.")
    hike = idea(bouldering, "Hike Breakneck Ridge", "Breakneck Ridge, Hudson Valley", 15, "outdoors",
                "Steep scramble with river views; train from Grand Central.")
    movement = idea(bouldering, "Climbing at Movement Gowanus", "Movement Gowanus, Brooklyn", 38, "sports",
                    "Big walls and a good café.", suggested_by: zoe)
    activity_poll(bouldering, [gym, hike, movement], kai => [gym, hike], luis => [hike, movement, gym])

    skating = event(climbing, "Ice skating night", "Skating under the lights, hot chocolate after.", from: 2, to: 12)
    skaters = %w[Kai Zoe Luis Mia].map { |name| guest(skating, name, budget: 30, likes: "Skating") }
    rink = idea(skating, "Ice skating at Bryant Park", "Bryant Park, Midtown", 20, "winter",
                "Free entry, skate rental extra.")
    finalize(skating, rink, day: 4, hour: 20)
    rsvp(skaters, [:going, :going, :maybe, nil])
  end

  def build_board_game_nights
    games = group("Board Game Nights", "games", "Strategy games, snacks and trash talk.")

    night = event(games, "Game night in January", "New year, new games.", from: 20, to: 40)
    guest(night, "Theo", budget: 20, likes: "Strategy games", days: [21, 28])
    %w[Ava Finn].each { |name| guest(night, name) }
    idea(night, "Board games at The Uncommons", "The Uncommons, Greenwich Village", 10, "games",
         "Hundreds of games and good coffee.")
    idea(night, "Board games at Hex & Co.", "Hex & Co., Upper West Side", 10, "games", "Cozy café with a huge library.")

    past_event(games, "Catan tournament", "Winner picks the next game.", days_ago: 14) do |e|
      players = %w[Theo Ava Finn].map { |name| guest(e, name, budget: 15, likes: "Catan") }
      catan = idea(e, "Catan at The Uncommons", "The Uncommons, Greenwich Village", 10, "games", "Bring your A-game.")
      finalize(e, catan, day: 1, hour: 19)
      rsvp(players, %i[going going going])
      nil
    end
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
                         scheduled_at: event.scheduled_at - shift.days, status: :completed)
    Availability.where(participant_id: event.participant_ids)
                .update_all(["available_on = available_on - ?::integer", shift])
    PollOption.where(poll_id: event.poll_ids).where.not(starts_at: nil)
              .update_all(["starts_at = starts_at - make_interval(days => ?::integer)", shift])
  end
end
