# Organizer side: create and delete polls. Results are shown on the event page.
# One "New poll" page makes an activity poll, a date poll, or both in one submit:
# a section left empty is skipped; if any poll is invalid, nothing is saved.
class PollsController < ApplicationController
  DEFAULT_QUESTIONS = {
    activities: "Which activity do you prefer?",
    dates: "When suits you best?"
  }.freeze

  DEFAULT_TIME = "19:00" # for a date poll day left without a time

  before_action :set_event
  before_action :ensure_event_open

  def new
    @activity_poll = new_poll(:activities)
    @date_poll = new_poll(:dates)
    @date_days = []
    @date_times = {}
  end

  def create
    @activity_poll = new_poll(:activities, question_param(:activity_poll))
    @date_poll = new_poll(:dates, question_param(:date_poll))
    build_activity_options
    build_date_options

    polls = []
    polls << @activity_poll if @activity_poll.poll_options.any?
    polls << @date_poll if @date_days.any?

    if polls.empty?
      flash.now[:alert] = "Pick at least two activities or two days."
      return render :new, status: :unprocessable_entity
    end

    all_valid = polls.map(&:valid?).all? # validate every poll, so each section shows its errors
    @missing_times.each { |day| @date_poll.errors.add(:base, "Pick a valid time for #{day.strftime('%a %d %b')}") }

    if all_valid && @missing_times.empty?
      Poll.transaction { polls.each(&:save!) }
      created = polls.one? ? "Poll created." : "#{polls.size} polls created."
      redirect_to_event notice: "#{created} Participants can now vote from their invite link."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    @event.polls.find(params[:id]).destroy
    redirect_to_event notice: "Poll deleted."
  end

  private

  # Poll.new rather than @event.polls.build, so a skipped poll never sits in @event.polls.
  def new_poll(kind, question = DEFAULT_QUESTIONS[kind])
    Poll.new(event: @event, kind: kind, question: question)
  end

  def question_param(scope)
    params.fetch(scope, {}).permit(:question)[:question]
  end

  # activity_poll[activity_ids][] = ticked activities (only this event's count).
  def build_activity_options
    ids = Array(params.dig(:activity_poll, :activity_ids)).compact_blank
    @event.activities.where(id: ids).order(:title).each do |activity|
      @activity_poll.poll_options.build(activity: activity)
    end
  end

  # date_poll[days] = "2027-01-12, 2027-01-15" (the calendar), date_poll[times][2027-01-12] = "19:00".
  # A day left without a time gets DEFAULT_TIME. Days with an impossible time go into
  # @missing_times; the form shows them again.
  def build_date_options
    times = params.dig(:date_poll, :times) || {}
    @date_days = picked_days(params.dig(:date_poll, :days))
    @date_times = {}
    @missing_times = []

    @date_days.each do |day|
      time = times[day.iso8601].to_s
      @date_times[day] = time
      starts_at = parse_time(day, time.presence || DEFAULT_TIME)

      if starts_at
        @date_poll.poll_options.build(starts_at: starts_at)
      else
        @missing_times << day
      end
    end
  end

  def picked_days(text)
    text.to_s.split(",").filter_map { |day| parse_iso_date(day.strip) }.uniq.sort
  end

  def parse_iso_date(text)
    Date.iso8601(text)
  rescue Date::Error
    nil
  end

  # nil for an impossible time ("25:99"), so it's reported.
  def parse_time(day, time)
    return if time.blank?

    Time.zone.parse("#{day.iso8601} #{time}")
  rescue ArgumentError
    nil
  end

  def redirect_to_event(**flash)
    redirect_to event_path(@event), status: :see_other, **flash
  end

  def set_event
    @event = current_user.events.find(params[:event_id])
  end

  def ensure_event_open
    return unless @event.final_plan?

    redirect_to_event alert: "This event has already been finalized."
  end
end
