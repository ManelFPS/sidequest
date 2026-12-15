# Error tracking: crashes on Heroku are sent to Sentry (EU region) with their stack trace.
# Only when SENTRY_DSN is set: a Heroku config var in production, never committed. Development
# sends only if a developer puts SENTRY_DSN in their own .env (to test this setup); tests never.
# Guests never agreed to anything, so no personal data is sent, and SentryScrubber removes
# invite tokens and signed calendar ids from URLs, headers, messages and breadcrumbs.
Sentry.init do |config|
  config.dsn = ENV.fetch("SENTRY_DSN", nil)
  config.enabled_environments = %w[production development]
  # Environment = Rails.env; release = the Heroku commit when dyno metadata is on.

  # Personal data off, set explicitly (sentry-ruby 7 replaced send_default_pii with these).
  data = config.data_collection
  data.user_info = false                # no IP addresses or user details
  data.cookies = false                  # no cookies (the session holds the guest's token)
  data.http_bodies = []                 # no form contents (budgets, preferences, passwords)
  data.url_query_params = false         # no query strings
  data.database_query_data = false
  data.queues = false
  data.stack_frame_variables = false
  # Only harmless request headers; Referer can hold an invite link, so it's left out.
  data.http_headers.request = Sentry::DataCollection::KeyValueCollection.new(
    mode: :allow_list, terms: %w[user-agent accept content-type host]
  )
  data.http_headers.response = false

  # No performance tracing or logs (free plan; less data leaves the app).
  config.traces_sample_rate = nil

  config.before_send = ->(event, _hint) { SentryScrubber.scrub_event(event) }
  config.before_breadcrumb = ->(breadcrumb, _hint) { SentryScrubber.scrub_breadcrumb(breadcrumb) }
end
