# Removes invite links and other keys from what we send to Sentry (config/initializers/sentry.rb).
# Guests have no account: the token in /invite/<token> is their login, and /calendar/<id>
# is a signed key. Rails' filter_parameters hides params, but not values inside URL paths.
module SentryScrubber
  FILTERED = "[FILTERED]".freeze

  PATTERNS = [
    %r{(/invite/)[^/?#\s"']+},                       # guest invite links
    %r{(/calendar/)[^/?#.\s"']+},                    # "Add to calendar" signed ids
    /((?:\A|[?&\s])[\w\[\]]*token[\w\[\]]*=)[^&#\s"']+/i # token=…, guest_participant_token=…
  ].freeze

  module_function

  # Strings are cleaned; hashes and arrays are cleaned all the way down; anything else is kept.
  def scrub(value)
    case value
    when String then PATTERNS.reduce(value) { |text, pattern| text.gsub(pattern, "\\1#{FILTERED}") }
    when Hash then value.transform_values { |item| scrub(item) }
    when Array then value.map { |item| scrub(item) }
    else value
    end
  end

  # Sentry's before_send hook: clean every field that can hold a URL or a message.
  def scrub_event(event)
    if (request = event.request)
      request.url = scrub(request.url)
      request.query_string = scrub(request.query_string)
      request.headers = scrub(request.headers)
      request.data = scrub(request.data)
      request.env = scrub(request.env)
    end
    event.message = scrub(event.message)
    event.transaction = scrub(event.transaction)
    event.extra = scrub(event.extra)
    event.exception&.values&.each { |exception| exception.value = scrub(exception.value) }
    event.breadcrumbs&.each { |breadcrumb| scrub_breadcrumb(breadcrumb) }
    event
  end

  # Sentry's before_breadcrumb hook.
  def scrub_breadcrumb(breadcrumb)
    breadcrumb.message = scrub(breadcrumb.message)
    breadcrumb.data = scrub(breadcrumb.data)
    breadcrumb
  end
end
