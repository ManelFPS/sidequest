class Event < ApplicationRecord
  belongs_to :group
  # Live refresh: finalize, undo finalize and edits reload the open dashboard and guest pages.
  after_commit :refresh_live_pages

  has_one :organizer, through: :group, source: :user

  # A finalized event points at its chosen activity: clear that first, or the
  # database refuses to delete the activities below. prepend: true makes it run
  # before the dependent: :destroy callbacks, which run in declaration order.
  before_destroy -> { update_column(:selected_activity_id, nil) }, prepend: true

  has_many :participants, dependent: :destroy
  has_many :availabilities, through: :participants
  has_many :activities, dependent: :destroy
  has_many :polls, dependent: :destroy

  has_one :ai_chat, dependent: :destroy

  belongs_to :selected_activity,
             class_name: "Activity",
             optional: true

  enum :status, {
    collecting: 0,
    planning: 1,
    finalized: 2,
    completed: 3
  }, validate: true

  # Prices and budgets are plain numbers in the event's currency; the organizer picks it.
  CURRENCIES = { "EUR" => "€", "USD" => "$", "GBP" => "£" }.freeze

  validates :name, :earliest_date, :latest_date, presence: true
  validates :currency, inclusion: { in: CURRENCIES.keys }

  validates :selected_activity_id, :scheduled_at,
            presence: true,
            if: :final_plan?

  validate :valid_date_range
  validate :valid_selected_activity, if: :final_plan?
  validate :scheduled_date_within_range, if: :final_plan?
  # Only when finalizing: once the day has passed, the event must still be savable.
  validate :scheduled_at_not_in_the_past, if: -> { finalized? && will_save_change_to_status? }

  # The stream that tells pages showing this quest to reload themselves (Turbo "refresh"): the
  # organizer's dashboard and the guests' quest page subscribe (turbo_stream_from *event.live_stream).
  # A refresh carries no data, so each page reloads with its own login or invite session. Kept
  # apart from the event's own stream (idea cards), so the SideKick chat page doesn't reload.
  def live_stream
    [self, :live]
  end

  # Turbo merges refreshes that come close together into one and skips the page whose own
  # request caused it.
  def refresh_live_pages
    broadcast_refresh_later_to(live_stream)
  end

  def currency_symbol
    CURRENCIES.fetch(currency, "€")
  end

  # "$12", "€12.50" (whole amounts without decimals, others with two): used by the views
  # (ApplicationHelper#money) and by SideKick's prompt and tools.
  def format_money(amount)
    precision = (amount.to_d % 1).zero? ? 0 : 2
    ActiveSupport::NumberHelper.number_to_currency(amount, unit: currency_symbol, format: "%u%n", precision: precision)
  end

  def final_plan?
    finalized? || completed?
  end

  # A finalized event is completed from the day after its plan. There's no scheduler, so
  # pages that show events call these first (lazy). complete_past! works on any scope,
  # e.g. current_user.events.complete_past!
  def self.complete_past!
    finalized.where(scheduled_at: ...Date.current.beginning_of_day).update_all(status: statuses[:completed])
  end

  def complete_if_past!
    return unless finalized? && scheduled_at.present? && scheduled_at < Date.current.beginning_of_day

    update_columns(status: :completed)
  end

  # "How was it?" (anonymous): the average of 1–5, nil before the first rating.
  def average_rating
    rated_participants.average(:rating)&.round(1)
  end

  def ratings_count
    rated_participants.count
  end

  # [[rating, comment], ...], newest first. Never names: ratings are anonymous.
  def rating_comments
    rated_participants.where.not(rating_comment: [nil, ""]).order(updated_at: :desc).pluck(:rating, :rating_comment)
  end

  # Undo "finalize" (organizer only, EventsController#reopen). Only the RSVP replies are
  # cleared, since they answered a plan that may change. The chosen activity and time stay
  # (prefilled in "Make it final" when there's no suggestion), and polls reopen with every vote untouched.
  def reopen!
    transaction do
      participants.update_all(rsvp: nil) # skips the "only once the plan is final" rule on purpose
      update!(status: :collecting)
    end
  end

  # Days participants (and date polls) can choose: the planning window, never in the past.
  # Empty once the window is over.
  def selectable_dates
    [earliest_date, Date.current].max..latest_date
  end

  # How many active participants said they're free on each day: { date => count }.
  def free_counts
    availabilities.merge(Participant.active).group(:available_on).count
  end

  # Who's coming, from the participants' replies to the final plan (RSVP).
  # Returns { going: [...], maybe: [...], not_going: [...], no_reply: [...] }, names A–Z.
  # Availabilities are preloaded for the "free that day" hint (Participant#free_on?).
  def attendance
    groups = { going: [], maybe: [], not_going: [], no_reply: [] }

    participants.active.includes(:availabilities).order(:name).each do |participant|
      groups[participant.rsvp&.to_sym || :no_reply] << participant
    end

    groups
  end

  # What "Make it final" is prefilled with (only a prefill: the organizer decides).
  # Activity: the winner of the latest activity poll with votes. Time: the winner of the latest
  # date poll with votes if still ahead and in the window, else the day most people are free
  # at 19:00. Returns { activity:, activity_poll:, starts_at:, date_poll:, free_count: }, or {}.
  def suggested_plan
    plan = {}
    voted = polls.includes(:poll_responses).order(created_at: :desc).select { |poll| poll.poll_responses.any? }

    if (poll = voted.find(&:activities?)) && (winner = poll_winner(poll))
      plan.merge!(activity: winner.activity, activity_poll: poll)
    end

    plan.merge(suggested_time(voted.find(&:dates?)))
  end

  # Who the group is still waiting for, while the event is open: { participant => to-dos },
  # where a to-do is :answer (no dates & preferences yet) or a Poll they haven't voted in.
  # Active participants only, without the organizer's own participant (no nudging yourself).
  def waiting_on
    return {} if final_plan?

    open_polls = polls.includes(:poll_responses).order(:created_at).to_a
    others = participants.active.order(:created_at).reject { |participant| participant.user_id == group.user_id }

    others.each_with_object({}) do |participant, waiting|
      todos = todos_for(participant, open_polls)
      waiting[participant] = todos if todos.any?
    end
  end

  # The group's other events with guests to copy (ParticipantsController#copy), newest first.
  def guest_list_sources
    group.events.where.not(id: id)
         .where(id: Participant.active.where(user_id: nil).select(:event_id))
         .order(earliest_date: :desc)
  end

  # Reuse another event's guest list: names only, each with a new personal link. Their
  # answers belong to the old event and aren't copied. Skips revoked guests, the organizer's
  # own participant and names already here. Returns the new participants.
  def copy_guests_from(other_event)
    taken = participants.pluck(:name).map(&:downcase)

    transaction do
      other_event.participants.active.where(user_id: nil).order(:created_at).filter_map do |guest|
        next if taken.include?(guest.name.downcase)

        taken << guest.name.downcase
        participants.create!(name: guest.name)
      end
    end
  end

  private

  # The top option of a poll, if anyone ranked it (none-of-the-above-only polls have none).
  def poll_winner(poll)
    top = poll.results.first
    top[:option] if top && top[:points].positive?
  end

  def suggested_time(date_poll)
    poll_time(date_poll) || best_free_time || {}
  end

  # The date poll's winner, if it's still ahead and inside the window.
  def poll_time(date_poll)
    winner = date_poll && poll_winner(date_poll)
    return unless winner && winner.starts_at > Time.current && selectable_dates.cover?(winner.starts_at.to_date)

    { starts_at: winner.starts_at, date_poll: date_poll }
  end

  # The day most people are free, at 19:00 (the organizer picks the real time).
  def best_free_time
    window = selectable_dates
    day, count = free_counts.select { |date, _count| window.cover?(date) }.min_by { |date, count| [-count, date] }
    return unless day

    starts_at = day.in_time_zone.change(hour: 19)
    { starts_at: starts_at, free_count: count } if starts_at > Time.current
  end

  def rated_participants
    participants.active.where.not(rating: nil)
  end

  # Uses the preloaded poll responses, so no query per participant.
  def todos_for(participant, open_polls)
    unvoted = open_polls.select do |poll|
      poll.poll_responses.none? { |response| response.participant_id == participant.id }
    end
    participant.submitted? ? unvoted : [:answer, *unvoted]
  end

  def valid_date_range
    return if earliest_date.blank? || latest_date.blank?
    return if latest_date >= earliest_date

    errors.add(:latest_date, "must be on or after the earliest date")
  end

  def valid_selected_activity
    return if selected_activity_id.blank?

    return unless selected_activity.nil? || selected_activity.event_id != id

    errors.add(:selected_activity_id, "must belong to this quest")
  end

  def scheduled_date_within_range
    return if scheduled_at.blank?
    return if earliest_date.blank? || latest_date.blank?
    return if scheduled_at.to_date.between?(earliest_date, latest_date)

    errors.add(:scheduled_at, "must be within the planning period")
  end

  def scheduled_at_not_in_the_past
    return if scheduled_at.blank? || scheduled_at >= Time.current

    errors.add(:scheduled_at, "can't be in the past")
  end
end
