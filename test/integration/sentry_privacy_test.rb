require "test_helper"
require "sentry/test_helper"

# What would really be sent to Sentry for an error on a guest's invite page.
class SentryPrivacyTest < ActiveSupport::TestCase
  include Sentry::TestHelper

  setup { setup_sentry_test }
  teardown { teardown_sentry_test }

  test "an event from an invite page carries no token, cookie, IP or Referer" do
    env = Rack::MockRequest.env_for(
      "https://sq.example/invite/aB3dEf9GhJ?token=secret123",
      "HTTP_REFERER" => "https://sq.example/invite/aB3dEf9GhJ",
      "HTTP_COOKIE" => "_sidequest_session=abc",
      "HTTP_USER_AGENT" => "Phone",
      "REMOTE_ADDR" => "203.0.113.9"
    )

    Sentry.with_scope do |scope|
      scope.set_rack_env(env)
      Sentry.capture_message("Broken on /invite/aB3dEf9GhJ")
    end

    # The request, message and user parts (the stack trace only quotes our source code).
    event = last_sentry_event.to_h
    sent = event.slice(:request, :message, :user, :extra, :breadcrumbs).to_json
    assert_not_includes sent, "aB3dEf9GhJ"
    assert_not_includes sent, "secret123"
    assert_not_includes sent, "_sidequest_session"
    assert_not_includes sent, "203.0.113.9"
    assert_includes sent, "/invite/[FILTERED]"
    assert_includes sent, "Phone" # harmless headers are kept
  end
end
